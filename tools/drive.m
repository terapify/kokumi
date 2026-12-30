// Loaded into a lab run by tools/lab.sh. Replays the steps in DRIVE, separated by "|", without the
// accessibility permission and without taking the focus from the person at the computer.
//
//   click:x,y            in points from the top left corner of the window
//   drag:x,y,x2,y2
//   tips                 writes each tooltip on screen and its place to kokumi.log in the lab
//   type:text            all at once; slow:text types it at a human pace
//   key:name[:cmd|shift] a letter, "," or esc, ret, up, down
//   size:w,h             of the content
//   dark:1               or dark:0
//   retina               moves the window to a Retina display, if there is one
//   wait:ms
//   shot:file.png        a capture of the window
//   film:folder          8 captures a second into folder/0000.png and on, until cut
//   quit
#import <AppKit/AppKit.h>
#import <objc/runtime.h>

static NSArray<NSString *> *g_steps;
static NSUInteger g_at;
static dispatch_source_t g_film;
static dispatch_group_t g_captures;
static int g_frame;

static void next(void);

static void after(double ms) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(ms * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ next(); });
}

static NSWindow *window(void) {
    for (NSWindow *w in NSApp.windows) if (w.contentView && (w.styleMask & NSWindowStyleMaskTitled)) return w;
    return nil;
}

static BOOL yes(id self, SEL cmd) { return YES; }
static BOOL yes_to(id self, SEL cmd, id event) { return YES; }
static id lab_window(id self, SEL cmd) { return window(); }

/// The window behaves as the key one while another app keeps the focus.
static void pretend_active(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        class_replaceMethod(NSWindow.class, @selector(isKeyWindow), (IMP)yes, "c@:");
        class_replaceMethod(NSApplication.class, @selector(keyWindow), (IMP)lab_window, "@@:");
        class_replaceMethod(NSApplication.class, @selector(isActive), (IMP)yes, "c@:");
        unsigned count;
        Class *all = objc_copyClassList(&count);
        for (unsigned i = 0; i < count; i++) {
            Class up = all[i];
            while (up && up != NSView.class) up = class_getSuperclass(up);
            if (up) class_replaceMethod(all[i], @selector(acceptsFirstMouse:), (IMP)yes_to, "c@:@");
        }
        free(all);
    });
}

static NSArray<NSNumber *> *numbers(NSString *text) {
    NSMutableArray *out = [NSMutableArray new];
    for (NSString *part in [text componentsSeparatedByString:@","]) [out addObject:@(part.doubleValue)];
    return out;
}

static void mouse(NSEventType type, double x, double y) {
    NSWindow *w = window();
    BOOL moved = type == NSEventTypeMouseMoved;
    NSPoint at = NSMakePoint(x, w.contentView.bounds.size.height - y);
    [NSApp postEvent:[NSEvent mouseEventWithType:type location:at modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:w.windowNumber context:nil eventNumber:0 clickCount:moved ? 0 : 1 pressure:type == NSEventTypeLeftMouseDown || type == NSEventTypeLeftMouseDragged] atStart:NO];
}

static void press(NSString *text, NSEventModifierFlags flags, unsigned short code) {
    for (int up = 0; up < 2; up++) {
        [NSApp postEvent:[NSEvent keyEventWithType:up ? NSEventTypeKeyUp : NSEventTypeKeyDown location:NSZeroPoint modifierFlags:flags timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:window().windowNumber context:nil characters:text charactersIgnoringModifiers:text isARepeat:NO keyCode:code] atStart:NO];
    }
}

static void named_key(NSString *spec) {
    NSArray<NSString *> *parts = [spec componentsSeparatedByString:@":"];
    NSDictionary *special = @{@"esc": @"\x1b", @"ret": @"\r", @"up": @"\uF700", @"down": @"\uF701"};
    NSDictionary *codes = @{@"esc": @53, @"ret": @36, @"up": @126, @"down": @125, @"a": @0, @"s": @1, @"f": @3, @"z": @6, @"c": @8, @"v": @9, @"b": @11, @"r": @15, @",": @43};
    NSEventModifierFlags flags = 0;
    if (parts.count > 1) flags = [parts[1] isEqual:@"shift"] ? NSEventModifierFlagShift : NSEventModifierFlagCommand;
    press(special[parts[0]] ?: parts[0], flags, [codes[parts[0]] unsignedShortValue]);
}

/// Types `text` and returns how many characters it had.
static int type_text(NSString *text, double gap_ms) {
    __block int count = 0;
    [text enumerateSubstringsInRange:NSMakeRange(0, text.length) options:NSStringEnumerationByComposedCharacterSequences usingBlock:^(NSString *c, NSRange a, NSRange b, BOOL *stop) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(gap_ms * NSEC_PER_MSEC * count++)), dispatch_get_main_queue(), ^{ press(c, 0, 0); });
    }];
    return count;
}

static NSTask *capture(NSString *path, long number) {
    NSTask *task = [NSTask new];
    task.launchPath = @"/usr/sbin/screencapture";
    task.arguments = @[@"-x", @"-o", [NSString stringWithFormat:@"-l%ld", number], path];
    return task;
}

/// Now and then `screencapture` leaves no file, and it exits 0 anyway.
static void shoot(NSString *path, long number, int tries) {
    NSTask *task = capture(path, number);
    task.terminationHandler = ^(NSTask *done) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if ([NSFileManager.defaultManager fileExistsAtPath:path]) { next(); return; }
            if (tries > 1) { shoot(path, number, tries - 1); return; }
            fprintf(stderr, "drive: no pude capturar %s\n", path.UTF8String);
            exit(3);
        });
    };
    [task launch];
}

static void next(void) {
    if (g_at >= g_steps.count) return;
    NSString *step = g_steps[g_at++];
    NSRange colon = [step rangeOfString:@":"];
    NSString *op = colon.length ? [step substringToIndex:colon.location] : step;
    NSString *arg = colon.length ? [step substringFromIndex:NSMaxRange(colon)] : @"";
    NSWindow *w = window();
    pretend_active();
    if ([op isEqual:@"click"] || [op isEqual:@"drag"]) {
        NSArray<NSNumber *> *p = numbers(arg);
        BOOL drag = [op isEqual:@"drag"];
        if (p.count != (drag ? 4 : 2)) { fprintf(stderr, "drive: %s\n", step.UTF8String); exit(2); }
        double x = p[0].doubleValue, y = p[1].doubleValue;
        double dx = drag ? p[2].doubleValue - x : 0, dy = drag ? p[3].doubleValue - y : 0;
        mouse(NSEventTypeMouseMoved, x, y);
        mouse(NSEventTypeLeftMouseDown, x, y);
        for (int i = 1; drag && i <= 10; i++) mouse(NSEventTypeLeftMouseDragged, x + dx * i / 10, y + dy * i / 10);
        mouse(NSEventTypeLeftMouseUp, x + dx, y + dy);
        after(drag ? 500 : 250);
    } else if ([op isEqual:@"tips"]) {
        for (NSView *v in w.contentView.subviews) {
            if (v.hidden || !v.toolTip.length) continue;
            NSRect r = [v convertRect:v.bounds toView:nil];
            fprintf(stderr, "tip %.0f,%.0f %.0fx%.0f %s\n", r.origin.x, w.contentView.bounds.size.height - NSMaxY(r), r.size.width, r.size.height, v.toolTip.UTF8String);
        }
        after(0);
    } else if ([op isEqual:@"type"]) {
        type_text(arg, 0);
        after(300);
    } else if ([op isEqual:@"slow"]) {
        after(type_text(arg, 45) * 45 + 300);
    } else if ([op isEqual:@"key"]) {
        named_key(arg);
        after(300);
    } else if ([op isEqual:@"size"]) {
        NSArray<NSNumber *> *p = numbers(arg);
        if (p.count != 2) { fprintf(stderr, "drive: %s\n", step.UTF8String); exit(2); }
        [w setContentSize:NSMakeSize(p[0].doubleValue, p[1].doubleValue)];
        after(400);
    } else if ([op isEqual:@"retina"]) {
        // On a plain display the images come out at half the size.
        for (NSScreen *screen in NSScreen.screens) {
            if (screen.backingScaleFactor < 2) continue;
            NSRect r = screen.visibleFrame;
            [w setFrameOrigin:NSMakePoint(NSMidX(r) - w.frame.size.width / 2, NSMidY(r) - w.frame.size.height / 2)];
            break;
        }
        after(600);
    } else if ([op isEqual:@"dark"]) {
        NSApp.appearance = [NSAppearance appearanceNamed:arg.boolValue ? NSAppearanceNameDarkAqua : NSAppearanceNameAqua];
        after(300);
    } else if ([op isEqual:@"wait"]) {
        after(arg.doubleValue);
    } else if ([op isEqual:@"shot"]) {
        [NSFileManager.defaultManager removeItemAtPath:arg error:nil];
        shoot(arg, (long)w.windowNumber, 3);
    } else if ([op isEqual:@"film"]) {
        long number = (long)w.windowNumber;
        g_film = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_global_queue(0, 0));
        dispatch_source_set_timer(g_film, DISPATCH_TIME_NOW, NSEC_PER_SEC / 8, NSEC_PER_MSEC);
        g_captures = dispatch_group_create();
        dispatch_source_set_event_handler(g_film, ^{
            NSTask *task = capture([NSString stringWithFormat:@"%@/%04d.png", arg, g_frame++], number);
            dispatch_group_enter(g_captures);
            task.terminationHandler = ^(NSTask *done) { dispatch_group_leave(g_captures); };
            [task launch];
        });
        dispatch_resume(g_film);
        after(50);
    } else if ([op isEqual:@"cut"]) {
        if (!g_film) { after(0); return; }
        // The last captures finish before anything else changes on screen.
        dispatch_source_set_cancel_handler(g_film, ^{ dispatch_group_notify(g_captures, dispatch_get_main_queue(), ^{ next(); }); });
        dispatch_source_cancel(g_film);
    } else if ([op isEqual:@"quit"]) {
        exit(0);
    } else {
        fprintf(stderr, "drive: no conozco el paso \"%s\"\n", step.UTF8String);
        exit(2);
    }
}

__attribute__((constructor)) static void start(void) {
    const char *steps = getenv("DRIVE");
    if (!steps) return;
    g_steps = [@(steps) componentsSeparatedByString:@"|"];
    // Not for the child processes of the app.
    unsetenv("DYLD_INSERT_LIBRARIES");
    unsetenv("DRIVE");
    after(1800);
}
