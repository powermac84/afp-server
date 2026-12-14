#pragma once
#import "ClassicHost.h"
#import "Presentation.h"

// All colors except the pixel artwork come from the user's current appearance.
static NSImage *Symbol(NSString *name, NSString *description) {
    return [NSImage imageWithSystemSymbolName:name accessibilityDescription:description];
}

static void PinWidth(NSView *view, CGFloat width) {
    [view.widthAnchor constraintEqualToConstant:width].active = YES;
}

static NSStackView *Stack(BOOL vertical, CGFloat spacing, NSArray *views) {
    NSStackView *stack = [NSStackView stackViewWithViews:views];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.orientation =
        vertical ? NSUserInterfaceLayoutOrientationVertical : NSUserInterfaceLayoutOrientationHorizontal;
    stack.alignment = vertical ? NSLayoutAttributeLeading : NSLayoutAttributeCenterY;
    stack.spacing = spacing;
    stack.distribution = NSStackViewDistributionFill;
    stack.detachesHiddenViews = YES;
    return stack;
}

static NSStackView *Row(NSArray *items) {
    return Stack(NO, 10, items);
}

static NSView *Space(void) {
    NSView *view = [NSView new];
    [view setContentHuggingPriority:1 forOrientation:NSLayoutConstraintOrientationHorizontal];
    [view setContentCompressionResistancePriority:1 forOrientation:NSLayoutConstraintOrientationHorizontal];
    return view;
}

static NSTextField *Type(NSString *text, CGFloat size, NSFontWeight weight) {
    NSTextField *field = [NSTextField labelWithString:text ?: @""];
    field.font = [NSFont systemFontOfSize:size weight:weight];
    field.lineBreakMode = NSLineBreakByTruncatingTail;
    field.maximumNumberOfLines = 1;
    [field setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                                    forOrientation:NSLayoutConstraintOrientationHorizontal];
    [field setContentCompressionResistancePriority:NSLayoutPriorityRequired
                                    forOrientation:NSLayoutConstraintOrientationVertical];
    return field;
}

static NSTextField *Title(NSString *title) {
    return Type(title, 15, NSFontWeightSemibold);
}

static NSTextField *Caption(NSString *text) {
    NSTextField *field = [NSTextField wrappingLabelWithString:text ?: @""];
    field.textColor = NSColor.secondaryLabelColor;
    field.font = [NSFont systemFontOfSize:13];
    field.selectable = YES;
    [field setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                                    forOrientation:NSLayoutConstraintOrientationHorizontal];
    [field setContentCompressionResistancePriority:NSLayoutPriorityRequired
                                    forOrientation:NSLayoutConstraintOrientationVertical];
    return field;
}

static NSTextField *Value(void) {
    NSTextField *field = Type(@"", 13, NSFontWeightRegular);
    field.selectable = YES;
    field.lineBreakMode = NSLineBreakByTruncatingMiddle;
    return field;
}

static void DisplayValue(NSTextField *field, NSString *text) {
    if (!field || [field.stringValue isEqualToString:text])
        return;
    field.stringValue = text ?: @"";
    field.toolTip = text;
}

static NSTextField *Key(NSString *text) {
    NSTextField *key = Type(text, 13, NSFontWeightRegular);
    key.textColor = NSColor.secondaryLabelColor;
    PinWidth(key, 124);
    return key;
}

static NSButton *Action(NSString *title, id target, SEL selector) {
    NSButton *button = [NSButton buttonWithTitle:title target:target action:selector];
    [button setContentCompressionResistancePriority:NSLayoutPriorityRequired
                                     forOrientation:NSLayoutConstraintOrientationHorizontal];
    return button;
}

static NSButton *Option(NSString *title, BOOL on, id target, SEL selector) {
    NSButton *button = [NSButton checkboxWithTitle:title target:target action:selector];
    button.state = on ? NSControlStateValueOn : NSControlStateValueOff;
    return button;
}

static NSTextField *Input(NSString *name, NSString *value) {
    NSTextField *field = [NSTextField textFieldWithString:S(value)];
    field.accessibilityLabel = name;
    [field setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                                    forOrientation:NSLayoutConstraintOrientationHorizontal];
    [field setContentHuggingPriority:100 forOrientation:NSLayoutConstraintOrientationHorizontal];
    return field;
}

static NSProgressIndicator *BusyIndicator(void) {
    NSProgressIndicator *spinner = [NSProgressIndicator new];
    spinner.controlSize = NSControlSizeSmall;
    spinner.style = NSProgressIndicatorStyleSpinning;
    spinner.displayedWhenStopped = NO;
    return spinner;
}

static NSBox *Rule(void) {
    NSBox *line = [NSBox new];
    line.boxType = NSBoxSeparator;
    return line;
}

static NSTextView *Readout(NSString *name, NSString *text) {
    NSScrollView *scroll = [NSTextView scrollablePlainDocumentContentTextView];
    scroll.hasVerticalScroller = YES;
    scroll.autohidesScrollers = YES;
    scroll.borderType = NSBezelBorder;
    NSTextView *view = scroll.documentView;
    view.editable = NO;
    view.selectable = YES;
    view.font = [NSFont monospacedSystemFontOfSize:12 weight:NSFontWeightRegular];
    view.textContainerInset = NSMakeSize(12, 10);
    view.accessibilityLabel = name;
    view.string = S(text);
    return view;
}

static NSArray *PageTitles(void) {
    return @[
        @"Overview", @"Shares", @"Connections", @"Accounts", @"Classic Metadata", @"Settings",
        @"Activity & Diagnostics", @"Updates"
    ];
}

static NSArray *SidebarItems(void) {
    return @[ @"Server", @0, @1, @2, @3, @"Tools", @4, @6, @7, @5 ];
}

@interface AFPList : NSTableView
@property (nonatomic, copy) NSArray *records;
@property (nonatomic, strong) NSLayoutConstraint *height;
@property (nonatomic, strong) NSTextField *empty;
@property (nonatomic, assign) BOOL updating;
@end
@implementation AFPList
@end
