#pragma once
#import <Cocoa/Cocoa.h>

// 48 × 44 pixels, two points per pixel. Each run stays aligned at 1× and 2×.
static NSImage *AFPClassicHostImage(void) {
    static const char rows[][49] = {
        "................................................",
        "..............KKKKKKKKKKKKKKKKKKKKKKKK..........",
        "............KKLLLLLLLLLLLLLLLLLLLLLLLLK.........",
        "...........KLLfSfSfSfSfSfSfSfSfSfSfSffLK........",
        ".........KKKKKKKKKKKKKKKKKKKKKKKKLfmSSSK........",
        "........KLLLLLLLLLLLLLLLLLLLLLLLmKSSSSSK........",
        ".......KLffffffffffffffffffffffffmKSSSSK........",
        ".......KLfffDDDDDDDDDDDDDDDDDLffLmKSmDSK........",
        ".......KLfmDDKKKKKKKKKKKKKKKKmmfLmKmDmDK........",
        ".......KLfmDKKdddddddddddddKKmmLLmKmDmDK........",
        ".......KLfmKKdiiiiiiiiiiiccdKKmLLmKmDmDK........",
        ".......KLfmKdickkkkcccccccccdKmLLmKmDmDK........",
        ".......KLfmKbickYyykkkkkkcccbKmLLmKmDmDK........",
        ".......KLfmKbcckYyyyyyyyykccbKmLLmKmDmDK........",
        ".......KLfmKbcckYrrrrrrrrkccbKmLLmKmDmDK........",
        ".......KLfmKbcckwwwwwwwwwkccbKmLLmKmDSSK........",
        ".......KLfmKbcckYyCyyyCyrkccbKmLLmKSSSSK........",
        ".......KLfmKbcckYCCCCCCCrkccbKmLLmKSSSSK........",
        ".......KLfmKbcckYyCyyyCyrkccbKmLLmKSSSSK........",
        ".......KLfmKbcckYyyyyyyyrkccbKmLLmKSSSSK........",
        ".......KLfmKKbcckkkkkkkkkccbKKmLLmKSSSSK........",
        ".......KLfmDKKbbbbbbbbbbbbbKKmmLLmKSSSSK........",
        ".......KLffmmKKKKKKKKKKKKKKKmmLLLmKSSSSK........",
        ".......KLfffLmmmmmmmmmmmmmmmLLLfLmKSSSSK........",
        ".......KLfffLLLLLLLLLLLLLLLLLLffLmKSSSSK........",
        ".......KLfffffffffffffffffffffffLmKSSDSK........",
        ".......KLfffffffffffffffffffffffLmKDSDSK........",
        ".......KLfffffffffffffffffffffffLmKDSDSK........",
        ".......KLffmLmLmLfffKKKKKKKKKKmfLmKDSDSKDDDD....",
        ".......KLffmLmLmLfffLLLLLLLLLLLfLmKDSDSK....D...",
        ".......KLffmLmLmLfffffffffffffffLmKDSDSK.....D..",
        ".......KLfffffffffffffffffffffffLmKDSDSK.....D..",
        ".......KLLLLLLLLLLLLLLLLLLLLLLLLLmKDDKKK....D...",
        ".......KmLmmmmmmmmmmmmmmmmmmmmmmmmKKKK+..DDD....",
        ".......+KSSSSSSSSSSSSSSSSSSSSSSSSKKK++++D.......",
        ".......++KDDDDDDDDDDDDDDDDDDDDDDD+++++++D.......",
        ".....KKKKKKKKKKKKKKKKKKKKKKKKKKKKKK++KKKKKK.....",
        "....KLmmSmmSmmSmmSmmSmmSmmSmmSmmmfK.KLmmmmSK....",
        "..+KLffSffSffSffSffSffSffSffSfffLK..KLSSSSSK....",
        ".+KLLSfSfSfSfSfSfSfSfSfSfSfSfffLSK+.KLffffmK....",
        ".KLffSffSffSLLLLLLLLLLLSffSfffLLSK+.KLffffmK....",
        ".KmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmK+.+KKKKKK+....",
        ".+KKKKKKKKKKKKKKKKKKKKKKKKKKKKKKK++..++++++.....",
        "..++++++++++++++++++++++++++++++++..............",
    };
    static const uint32_t palette[128] = {
        ['+'] = 0x000000,  // contact shadow
        ['C'] = 0x935720,
        ['K'] = 0x333241,
        ['D'] = 0x645E60,
        ['S'] = 0x968D83,
        ['m'] = 0xBEB6A7,
        ['f'] = 0xE1DBCC,
        ['L'] = 0xFFF9E9,
        ['d'] = 0x194979,
        ['b'] = 0x2165AD,
        ['c'] = 0x3487DC,
        ['i'] = 0x70C1F6,
        ['k'] = 0x122C58,
        ['Y'] = 0xFFFBD1,
        ['y'] = 0xFFDC75,
        ['r'] = 0xC1934B,
        ['w'] = 0xFFF8CB,
    };
    return [NSImage imageWithSize:NSMakeSize(96, 88) flipped:YES drawingHandler:^BOOL(NSRect bounds) {
        NSColor *colors[128] = { nil };
        CGFloat unit = NSWidth(bounds) / 48.0;
        for (NSInteger y = 0; y < 44; ++y) {
            for (NSInteger x = 0; x < 48;) {
                unsigned char key = rows[y][x];
                NSInteger start = x++;
                while (x < 48 && rows[y][x] == key) ++x;
                if (key == '.') continue;
                if (!colors[key]) {
                    uint32_t rgb = palette[key];
                    colors[key] = [NSColor colorWithSRGBRed:(rgb >> 16) / 255.0
                                                      green:((rgb >> 8) & 255) / 255.0
                                                       blue:(rgb & 255) / 255.0
                                                      alpha:key == '+' ? 0.13 : 1.0];
                }
                [colors[key] setFill];
                NSRectFillUsingOperation(NSMakeRect(start * unit, y * unit, (x - start) * unit, unit),
                                         NSCompositingOperationSourceOver);
            }
        }
        return YES;
    }];
}
