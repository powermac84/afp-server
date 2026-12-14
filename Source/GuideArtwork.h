#pragma once
#import <Cocoa/Cocoa.h>

// 640 × 480 reference diagram in top-left coordinates. All the artwork is
// drawn locally. Keep the action bounds in sync with AFPGuidePicture.
static NSColor *GuideInk(unsigned rgb) {
    return [NSColor colorWithSRGBRed:((rgb >> 16) & 255) / 255.0
                              green:((rgb >> 8) & 255) / 255.0
                               blue:(rgb & 255) / 255.0 alpha:1];
}

enum {
    GInk = 0x182444, GSlate = 0x40567E, GSheet = 0xF5F4EB, GBlue = 0x28549A,
    GWhite = 0xFFFFFF, GShade = 0xC6D0E0, GPlain = 0xE2E6EC, GSelect = 0xC2DAFF
};

static void GuideRect(CGFloat x, CGFloat y, CGFloat w, CGFloat h, unsigned color) {
    [GuideInk(color) setFill];
    NSRectFill(NSMakeRect(x, y, w, h));
}

static void GuideFrame(CGFloat x, CGFloat y, CGFloat w, CGFloat h, unsigned color) {
    GuideRect(x, y, w, h, GInk);
    GuideRect(x+1, y+1, w-2, h-2, color);
}

static void GuideText(NSString *text, CGFloat x, CGFloat y, CGFloat size, unsigned color, BOOL centered) {
    NSDictionary *attrs = @{
        NSFontAttributeName: [NSFont systemFontOfSize:size weight:NSFontWeightSemibold],
        NSForegroundColorAttributeName: GuideInk(color)
    };
    if (centered)
        x -= round([text sizeWithAttributes:attrs].width / 2);
    [text drawAtPoint:NSMakePoint(x, y) withAttributes:attrs];
}

static void GuideButton(NSString *text, int x, int y, int width, BOOL primary) {
    GuideRect(x+1, y+2, width, 20, GInk);
    GuideFrame(x, y, width, 20, primary ? GBlue : GWhite);
    GuideText(text, x + width / 2, y + 2, 13, primary ? GWhite : GInk, YES);
}

static void GuidePanel(int x, int y, int w, int h, NSString *title) {
    GuideRect(x+5, y+6, w, h, GInk);
    GuideFrame(x, y, w, h, GSheet);
    GuideFrame(x, y, w, 23, GShade);
    for (int i = 0; i < 4; i++)
        GuideRect(x+24, y+6+i*3, w-32, 1, 0x8B9AB4);
    GuideFrame(x+7, y+6, 11, 11, GWhite);
    GuideRect(x+w/2-57, y+1, 114, 21, GShade);
    GuideText(title, x+w/2, y+3, 14, GInk, YES);
}

static void GuideDisk(int x, int y, NSString *label, BOOL shared) {
    GuideRect(x-18, y+5, 37, 22, GInk);
    GuideFrame(x-17, y+2, 34, 18, shared ? 0x90D5F9 : GWhite);
    GuideFrame(x-18, y+16, 36, 10, shared ? 0x4C8DC8 : GShade);
    GuideRect(x-13, y+20, 15, 2, GInk);
    GuideRect(x+10, y+20, 4, 2, shared ? 0xFFF86F : GBlue);
    if (shared) {
        GuideRect(x-9, y+7, 18, 2, GInk);
        GuideFrame(x-11, y+5, 6, 6, GWhite);
        GuideFrame(x+5, y+5, 6, 6, GWhite);
    }
    GuideText(label, x+1, y+31, 13, GInk, YES);
    GuideText(label, x, y+30, 13, GWhite, YES);
}

static void GuideDesktop(NSInteger step) {
    NSGradient *sky = [[NSGradient alloc] initWithStartingColor:GuideInk(0x677CC3)
                                                   endingColor:GuideInk(0x374E90)];
    [sky drawInRect:NSMakeRect(0, 0, 640, 480) angle:90];
    // Two interlocking pixels echo the shared-volume symbol on the disks.
    for (int row = 0; row < 8; row++) {
        for (int x = 25 + (row % 2)*42; x < 640; x += 84) {
            int y = 52 + row*64;
            [[NSColor colorWithWhite:1 alpha:0.105] setFill];
            for (NSValue *rect in @[[NSValue valueWithRect:NSMakeRect(x,y,5,5)],
                                     [NSValue valueWithRect:NSMakeRect(x+5,y+2,6,1)],
                                     [NSValue valueWithRect:NSMakeRect(x+11,y,5,5)]])
                NSRectFillUsingOperation(rect.rectValue, NSCompositingOperationSourceOver);
        }
    }
    GuideRect(0,0,640,27,GSheet);
    GuideRect(0,26,640,1,GInk);
    GuideRect(7,2,55,22,step == 0 ? GBlue : GShade);
    GuideText(@"Apple",34,5,13,step == 0 ? GWhite : GInk,YES);
    GuideText(@"File     Edit     View     Special",78,5,13,GInk,NO);
    GuideText((step == 0 || step == 5) ? @"Finder" : @"Chooser", 590,5,13,GInk,YES);
    GuideDisk(595,34,@"Local Disk",NO);
    GuideText(@"MAC OS 9   /   APPLESHARE", 21,441,11,0xD6E4FF,NO);
    GuideText([NSString stringWithFormat:@"0%ld   /   06",(long)step+1],568,441,11,GWhite,NO);
}

static void GuideMenu(void) {
    GuideRect(12,30,193,196,GInk);
    GuideFrame(9,26,193,196,GSheet);
    GuideText(@"About This Computer",19,34,13,GInk,NO);
    GuideRect(10,57,191,1,GShade);
    GuideText(@"System Profiler",19,65,13,GInk,NO);
    GuideText(@"Calculator",19,88,13,GInk,NO);
    GuideRect(10,112,191,21,GBlue);
    GuideText(@"Chooser",19,114,14,GWhite,NO);
    GuideText(@"Control Panels               ▸",19,140,13,GInk,NO);
    GuideText(@"Recent Items                 ▸",19,165,13,GInk,NO);
    GuideText(@"Stickies",19,190,13,GInk,NO);
}

static void GuideChooser(void) {
    GuidePanel(83,55,472,320,@"Chooser");
    GuideFrame(97,84,214,278,GWhite);
    GuideFrame(115,89,68,53,GSelect);
    GuideFrame(133,95,31,20,GInk);
    GuideRect(136,98,25,14,0x80C7ED);
    GuideRect(147,114,4,5,GInk);
    GuideRect(139,118,20,2,GInk);
    GuideFrame(143,102,12,8,GWhite);
    GuideText(@"AppleShare",149,124,11,GInk,YES);
    GuideText(@"Select a file server",331,84,13,GInk,NO);
    GuideFrame(331,105,207,176,GWhite);
    GuideRect(523,106,14,174,GShade);
    GuideButton(@"Server IP Address…",332,291,145,YES);
    GuideButton(@"OK",489,291,48,NO);
    GuideRect(331,325,206,1,GShade);
    GuideText(@"AppleTalk",331,336,12,GSlate,NO);
    GuideText(@"◉ Active    ○ Inactive",407,336,12,GSlate,NO);
}

static void GuideAddress(void) {
    GuidePanel(131,105,378,193,@"AppleShare");
    GuideText(@"Enter the Server Address",150,140,15,GInk,NO);
    GuideFrame(150,168,338,24,GWhite);
    GuideRect(150,213,338,1,GShade);
    GuideText(@"TCP/IP",150,258,12,GSlate,NO);
    GuideButton(@"Cancel",333,257,69,NO);
    GuideButton(@"Connect",416,257,71,YES);
}

static void GuideLogin(void) {
    GuidePanel(125,84,389,261,@"AppleShare");
    GuideText(@"Connect to “Studio Mac” as",148,123,15,GInk,NO);
    GuideText(@"○  Guest",186,158,13,GSlate,NO);
    GuideText(@"◉  Registered User",186,188,13,GInk,NO);
    GuideText(@"Name",186,215,13,GInk,NO);
    GuideText(@"Password",186,242,13,GInk,NO);
    GuideFrame(261,213,218,21,GWhite);
    GuideFrame(261,240,120,21,GWhite);
    GuideButton(@"Cancel",344,300,67,NO);
    GuideButton(@"Connect",426,300,72,YES);
}

static void GuideVolumes(void) {
    GuidePanel(125,79,389,268,@"Studio Mac");
    GuideText(@"Select the items you want to use",154,115,15,GInk,NO);
    GuideFrame(181,147,270,77,GWhite);
    GuideRect(183,149,220,36,GSelect);
    GuideText(@"Exchange",189,150,13,GInk,NO);
    GuideText(@"Studio Files",189,168,13,GInk,NO);
    GuideFrame(416,151,13,13,GWhite);
    GuideFrame(416,169,13,13,GWhite);
    GuideText(@"Checked items will be opened at startup.",153,237,13,GSlate,NO);
    GuideButton(@"Cancel",351,303,67,NO);
    GuideButton(@"OK",434,303,60,YES);
}

static NSImage *AFPGuideDiagram(NSInteger step) {
    return [NSImage imageWithSize:NSMakeSize(640, 480) flipped:YES drawingHandler:^BOOL(NSRect rect) {
        GuideDesktop(step);
        switch (step) {
        case 0: GuideMenu(); break;
        case 1: GuideChooser(); break;
        case 2: GuideAddress(); break;
        case 3: GuideLogin(); break;
        case 4: GuideVolumes(); break;
        case 5:
            GuideDisk(474,92,@"Studio Files",YES);
            GuideDisk(577,92,@"Exchange",YES);
            break;
        default: return NO;
        }
        return YES;
    }];
}
