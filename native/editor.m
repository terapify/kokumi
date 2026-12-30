// The native pieces of Kokumi: two NSTextViews placed over the Blood window, one for the file and
// one for the message to Claude. Blood 0.0.26 draws multi-line text but cannot edit it
// (anomalyco/blood#2249); AppKit also gives us accents, IME, undo and spell checking. Everything
// here runs on the main thread, which owns the Blood loop.
#import <AppKit/AppKit.h>
#import <fcntl.h>
#import <unistd.h>

enum { FILE_TEXT, ASK_TEXT, FIELDS };
// What the person asked for from the keyboard. `editor.blood` turns them into messages.
enum { CMD_MAIN = 1, CMD_SIDE, CMD_SEND, CMD_USE, CMD_UP, CMD_DOWN, CMD_SETTINGS, CMD_REFRESH };

@class KokumiText;
@interface KokumiEditor : NSObject <NSTextViewDelegate>
@property(nonatomic, strong) NSScrollView *scroll;
@property(nonatomic, strong) KokumiText *text;
/// Its own: with the one of the window, undoing in one field would change the other.
@property(nonatomic, strong) NSUndoManager *undo;
/// It had the caret when it was hidden, so it takes it back when it is shown.
@property(nonatomic) BOOL wasFocused;
@end

static KokumiEditor *g_editors[FIELDS];
static int g_pipe[2] = {-1, -1};
static uint32_t g_commands[32];
static uint32_t g_waiting;

/// Wakes the Blood loop. A full pipe already means a wake is pending.
static void wake(void) { (void)!write(g_pipe[1], "e", 1); }

static void command(uint32_t what) {
    if (g_waiting < sizeof g_commands / sizeof g_commands[0]) g_commands[g_waiting++] = what;
    wake();
}

@interface KokumiText : NSTextView
@property(nonatomic) BOOL asks;
/// When it last let the caret go, in seconds since the Mac started, or 0.
@property(nonatomic) NSTimeInterval left;
@property(nonatomic, copy) NSString *hint;
@property(nonatomic, strong) NSColor *hintColor;
@end
@implementation KokumiText
/// Catches the shortcuts that belong to the app while the caret is in the text.
- (BOOL)performKeyEquivalent:(NSEvent *)event {
    NSEventModifierFlags mods = event.modifierFlags & (NSEventModifierFlagCommand | NSEventModifierFlagShift | NSEventModifierFlagOption | NSEventModifierFlagControl);
    if (self.window.firstResponder == self && mods == NSEventModifierFlagCommand) {
        NSString *key = event.charactersIgnoringModifiers.lowercaseString;
        uint32_t what = 0;
        if ([key isEqualToString:@"s"]) what = CMD_MAIN;
        if ([key isEqualToString:@"b"]) what = CMD_SIDE;
        if ([key isEqualToString:@"r"]) what = CMD_REFRESH;
        if ([key isEqualToString:@","]) what = CMD_SETTINGS;
        if ([key isEqualToString:@"\r"] && self.asks) what = CMD_USE;
        if (what) { command(what); return YES; }
        if (!self.asks && ([key isEqualToString:@"f"] || [key isEqualToString:@"g"])) {
            NSMenuItem *find = [NSMenuItem new];
            find.tag = [key isEqualToString:@"f"] ? NSTextFinderActionShowFindInterface : NSTextFinderActionNextMatch;
            [self performTextFinderAction:find];
            return YES;
        }
    }
    return [super performKeyEquivalent:event];
}
- (BOOL)resignFirstResponder {
    BOOL ok = [super resignFirstResponder];
    if (ok) self.left = NSProcessInfo.processInfo.systemUptime;
    return ok;
}
- (void)drawRect:(NSRect)dirty {
    [super drawRect:dirty];
    if (self.hint.length == 0 || self.string.length > 0) return;
    NSPoint at = NSMakePoint(self.textContainerInset.width + self.textContainer.lineFragmentPadding, self.textContainerInset.height);
    [self.hint drawAtPoint:at withAttributes:@{NSFontAttributeName : self.font, NSForegroundColorAttributeName : self.hintColor ?: NSColor.secondaryLabelColor}];
}
@end

/// Hands the keyboard back to the Blood view, or its own fields and shortcuts never hear it.
static void hand_back(KokumiEditor *e) {
    if (e.scroll.window.firstResponder != e.text) return;
    for (NSView *v in e.scroll.superview.subviews) {
        BOOL ours = NO;
        for (int i = 0; i < FIELDS; i++) ours = ours || (g_editors[i] && v == g_editors[i].scroll);
        if (!ours && !v.hidden && v.acceptsFirstResponder) { [e.scroll.window makeFirstResponder:v]; return; }
    }
}

@implementation KokumiEditor
- (NSUndoManager *)undoManagerForTextView:(NSTextView *)view {
    (void)view;
    return self.undo;
}
- (void)textDidChange:(NSNotification *)note {
    (void)note;
    if (self.text.hint) self.text.needsDisplay = YES;
    wake();
}
/// In the message box, Return sends and Shift-Return starts a line. While an accent or a character
/// is being composed macOS does not call this, so Return then only accepts it.
- (BOOL)textView:(NSTextView *)view doCommandBySelector:(SEL)what {
    if (!self.text.asks) return NO;
    BOOL empty = view.string.length == 0;
    if (what == @selector(insertNewline:)) {
        if (NSApp.currentEvent.modifierFlags & NSEventModifierFlagShift) return NO;
        command(CMD_SEND);
        return YES;
    }
    if (empty && what == @selector(moveUp:)) { command(CMD_UP); return YES; }
    if (empty && what == @selector(moveDown:)) { command(CMD_DOWN); return YES; }
    if (what == @selector(insertTab:) || what == @selector(cancelOperation:)) {
        hand_back(self);
        self.text.left = 0;
        return YES;
    }
    return NO;
}
@end

static NSWindow *host_window(void) {
    for (NSWindow *w in NSApp.windows)
        if (w.contentView != nil && (w.styleMask & NSWindowStyleMaskTitled)) return w;
    return nil;
}

/// The strip at the top that is always empty, but for the buttons on its left. `view.blood` draws
/// the header of a file right below it.
enum { STRIP = 30, STRIP_BUTTONS = 120 };

/// A double click on the empty strip at the top does what it does in any other window: whatever the
/// person chose in System Settings, and by default the window grows or goes back to its size.
static BOOL on_strip(NSWindow *w, NSEvent *event) {
    if (event.window != w || w.attachedSheet || (w.styleMask & NSWindowStyleMaskFullScreen)) return NO;
    NSPoint at = event.locationInWindow;
    CGFloat down = w.frame.size.height - at.y;
    return at.x >= STRIP_BUTTONS && at.x <= w.frame.size.width && down >= 0 && down <= STRIP;
}

static void watch_title_bar(NSWindow *win) {
    static id monitor;
    static BOOL twice;
    if (monitor) return;
    __weak NSWindow *host = win;
    NSEventMask mask = NSEventMaskLeftMouseDown | NSEventMaskLeftMouseUp;
    monitor = [NSEvent addLocalMonitorForEventsMatchingMask:mask handler:^NSEvent *(NSEvent *event) {
        NSWindow *w = host;
        if (event.type == NSEventTypeLeftMouseDown) {
            twice = w && event.clickCount == 2 && on_strip(w, event);
            // Nobody else sees the second click: moving the window with it would hide its end from us.
            return twice ? nil : event;
        }
        if (!twice) return event;
        twice = NO;
        NSString *what = [NSUserDefaults.standardUserDefaults stringForKey:@"AppleActionOnDoubleClick"];
        if (w == nil || !on_strip(w, event) || [what isEqualToString:@"None"]) return nil;
        if ([what isEqualToString:@"Minimize"]) [w miniaturize:nil];
        else [w zoom:nil];
        return nil;
    }];
}

static KokumiEditor *editor(uint32_t which) {
    if (which >= FIELDS) return nil;
    if (g_editors[which]) return g_editors[which];
    NSWindow *win = host_window();
    if (!win) return nil;
    watch_title_bar(win);
    KokumiEditor *e = [KokumiEditor new];
    e.undo = [NSUndoManager new];
    NSScrollView *sv = [KokumiText scrollableTextView];
    KokumiText *tv = (KokumiText *)sv.documentView;
    BOOL ask = which == ASK_TEXT;
    // The file follows the window while it is being dragged to a new size, when the Blood loop does
    // not run. The message box keeps its size and stays at the bottom.
    sv.autoresizingMask = ask ? NSViewMaxYMargin : NSViewWidthSizable | NSViewHeightSizable;
    sv.hidden = YES;
    sv.drawsBackground = YES;
    sv.autohidesScrollers = YES;
    tv.delegate = e;
    tv.richText = NO;
    tv.allowsUndo = YES;
    tv.usesFindBar = !ask;
    tv.incrementalSearchingEnabled = !ask;
    // Instruction files hold code: never rewrite what was typed.
    tv.automaticQuoteSubstitutionEnabled = NO;
    tv.automaticDashSubstitutionEnabled = NO;
    tv.automaticTextReplacementEnabled = NO;
    tv.automaticSpellingCorrectionEnabled = NO;
    tv.automaticLinkDetectionEnabled = NO;
    tv.font = ask ? [NSFont systemFontOfSize:13] : [NSFont monospacedSystemFontOfSize:13 weight:NSFontWeightRegular];
    tv.textContainerInset = ask ? NSMakeSize(4, 7) : NSMakeSize(19, 12);
    if (ask) {
        tv.asks = YES;
        tv.hint = @"Pregunta o pide un cambio";
        tv.accessibilityLabel = tv.hint;
        sv.wantsLayer = YES;
        sv.layer.cornerRadius = 6;
        sv.layer.masksToBounds = YES;
    }
    e.scroll = sv;
    e.text = tv;
    [win.contentView addSubview:sv];
    g_editors[which] = e;
    return e;
}

static NSColor *rgb(uint32_t c) {
    return [NSColor colorWithSRGBRed:((c >> 16) & 255) / 255.0 green:((c >> 8) & 255) / 255.0
                                blue:(c & 255) / 255.0 alpha:1];
}

/// The read end of the pipe that says "something changed", or -1.
int32_t pt_wake_fd(void) {
    if (g_pipe[0] < 0) {
        if (pipe(g_pipe) != 0) return -1;
        for (int i = 0; i < 2; i++) {
            fcntl(g_pipe[i], F_SETFL, O_NONBLOCK);
            fcntl(g_pipe[i], F_SETFD, FD_CLOEXEC);
        }
    }
    return g_pipe[0];
}

void pt_wake_drain(void) {
    char buf[256];
    while (g_pipe[0] >= 0 && read(g_pipe[0], buf, sizeof buf) > 0) {}
}

/// Places a field, in points from the window's top left. `shown` 0 hides it.
void pt_editor_place(uint32_t which, float x, float y, float w, float h, uint32_t shown) {
    KokumiEditor *e = editor(which);
    if (!e) return;
    BOOL hide = shown == 0 || w < 1 || h < 1;
    if (!hide) {
        NSView *root = e.scroll.superview;
        NSRect want = NSMakeRect(x, root.isFlipped ? y : root.bounds.size.height - y - h, w, h);
        if (!NSEqualRects(e.scroll.frame, want)) e.scroll.frame = want;
    }
    if (e.scroll.hidden != hide) {
        if (hide) {
            // A click on the button that hides it has already taken the caret away.
            BOOL justLeft = e.text.left > 0 && NSProcessInfo.processInfo.systemUptime - e.text.left < 1;
            e.wasFocused = e.scroll.window.firstResponder == e.text || justLeft;
            hand_back(e);
        }
        e.scroll.hidden = hide;
        if (!hide && e.wasFocused) [e.scroll.window makeFirstResponder:e.text];
    }
}

enum { TIPS = 2 };

/// Holds a tooltip over something Blood draws, and lets every click through.
@interface KokumiTip : NSView
@end
@implementation KokumiTip
- (NSView *)hitTest:(NSPoint)point { (void)point; return nil; }
- (BOOL)isAccessibilityElement { return NO; }
@end

/// Places a tooltip, in points from the window's top left. Without text there is none.
void pt_tip(uint32_t which, float x, float y, float w, float h, const uint8_t *bytes, size_t n) {
    static KokumiTip *tips[TIPS];
    if (which >= TIPS) return;
    KokumiTip *tip = tips[which];
    if (n == 0) {
        if (tip && !tip.hidden) { tip.toolTip = nil; tip.hidden = YES; }
        return;
    }
    NSView *root = host_window().contentView;
    if (!root) return;
    if (!tip) {
        tip = tips[which] = [KokumiTip new];
        [root addSubview:tip];
    }
    NSRect want = NSMakeRect(x, root.isFlipped ? y : root.bounds.size.height - y - h, w, h);
    if (!NSEqualRects(tip.frame, want)) tip.frame = want;
    NSString *text = [[NSString alloc] initWithBytes:bytes length:n encoding:NSUTF8StringEncoding];
    // Setting it again would close the one on screen.
    if (![tip.toolTip isEqualToString:text]) tip.toolTip = text;
    tip.hidden = NO;
}

/// How wide a text is in the font of the row under the message to Claude.
float pt_width(const uint8_t *bytes, size_t n) {
    NSString *text = [[NSString alloc] initWithBytes:bytes length:n encoding:NSUTF8StringEncoding];
    NSFont *font = [NSFont systemFontOfSize:12.5 weight:NSFontWeightMedium];
    return (float)[text sizeWithAttributes:@{NSFontAttributeName: font}].width;
}

/// Puts the caret in a field that is on screen.
void pt_editor_focus(uint32_t which) {
    KokumiEditor *e = editor(which);
    if (e && !e.scroll.hidden) [e.scroll.window makeFirstResponder:e.text];
}

void pt_editor_colors(uint32_t which, uint32_t bg, uint32_t fg, uint32_t caret, uint32_t hint, uint32_t dark) {
    KokumiEditor *e = editor(which);
    if (!e) return;
    e.scroll.appearance = [NSAppearance appearanceNamed:dark ? NSAppearanceNameDarkAqua : NSAppearanceNameAqua];
    e.scroll.backgroundColor = rgb(bg);
    e.text.backgroundColor = rgb(bg);
    e.text.textColor = rgb(fg);
    e.text.insertionPointColor = rgb(caret);
    e.text.hintColor = rgb(hint);
}

/// Replaces the whole text and forgets the undo history. Does not count as an edit.
uint32_t pt_editor_set(uint32_t which, const uint8_t *bytes, size_t n) {
    KokumiEditor *e = editor(which);
    if (!e) return 0;
    NSString *s = [[NSString alloc] initWithBytes:bytes length:n encoding:NSUTF8StringEncoding];
    if (!s) return 0;
    e.text.string = s;
    [e.undo removeAllActions];
    // The person goes on writing after the last word of a message, and reads a file from the top.
    NSRange at = NSMakeRange(e.text.asks ? s.length : 0, 0);
    [e.text setSelectedRange:at];
    [e.text scrollRangeToVisible:at];
    e.text.needsDisplay = YES;
    return 1;
}

uint64_t pt_editor_len(uint32_t which) {
    return which < FIELDS && g_editors[which] ? [g_editors[which].text.string lengthOfBytesUsingEncoding:NSUTF8StringEncoding] : 0;
}

/// Copies the UTF-8 text and returns its length, or 0 when it does not fit.
uint64_t pt_editor_copy(uint32_t which, uint8_t *out, size_t cap) {
    if (which >= FIELDS || !g_editors[which]) return 0;
    NSData *d = [g_editors[which].text.string dataUsingEncoding:NSUTF8StringEncoding];
    if (d.length > cap) return 0;
    memcpy(out, d.bytes, d.length);
    return d.length;
}

/// The height the text of a field needs when it is `w` points wide.
float pt_editor_height(uint32_t which, float w) {
    KokumiEditor *e = editor(which);
    if (!e || w < 40) return 0;
    if (fabs(e.scroll.frame.size.width - w) > 0.5) {
        NSRect f = e.scroll.frame;
        f.size.width = w;
        e.scroll.frame = f;
    }
    NSLayoutManager *lm = e.text.layoutManager;
    [lm ensureLayoutForTextContainer:e.text.textContainer];
    return (float)ceil([lm usedRectForTextContainer:e.text.textContainer].size.height + 2 * e.text.textContainerInset.height);
}

/// The oldest shortcut pressed since the last call, or 0.
uint32_t pt_take_command(void) {
    if (g_waiting == 0) return 0;
    uint32_t c = g_commands[0];
    g_waiting -= 1;
    memmove(g_commands, g_commands + 1, g_waiting * sizeof g_commands[0]);
    return c;
}

/// 1 when macOS is using its dark appearance.
uint32_t pt_dark(void) {
    [NSApplication sharedApplication];
    NSAppearanceName best = [NSApp.effectiveAppearance bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]];
    return [best isEqualToString:NSAppearanceNameDarkAqua];
}

/// Shows the windows of another copy of Kokumi.
void pt_bring_forward(int32_t pid) {
    if (pid > 0) [[NSRunningApplication runningApplicationWithProcessIdentifier:pid] activateWithOptions:NSApplicationActivateAllWindows];
}

static NSData *g_picked;

/// Asks for a folder and waits. Returns the length of its path, or 0 when nothing was chosen.
uint64_t pt_pick_folder(const uint8_t *start, size_t n) {
    NSOpenPanel *panel = [NSOpenPanel openPanel];
    panel.canChooseDirectories = YES;
    panel.canChooseFiles = NO;
    panel.canCreateDirectories = YES;
    panel.prompt = @"Elegir";
    NSString *dir = [[NSString alloc] initWithBytes:start length:n encoding:NSUTF8StringEncoding];
    if (dir.length) panel.directoryURL = [NSURL fileURLWithPath:dir isDirectory:YES];
    g_picked = [panel runModal] == NSModalResponseOK ? [panel.URL.path dataUsingEncoding:NSUTF8StringEncoding] : nil;
    return g_picked.length;
}

uint64_t pt_picked(uint8_t *out, size_t cap) {
    if (g_picked.length > cap) return 0;
    memcpy(out, g_picked.bytes, g_picked.length);
    return g_picked.length;
}
