//
//  EZBaseQueryWindow.m
//  Easydict
//
//  Created by tisfeng on 2022/11/19.
//  Copyright © 2022 izual. All rights reserved.
//

#import "EZBaseQueryWindow.h"
#import "EZTitlebar.h"
#import "EZWindowManager.h"
#import "NSImage+EZResize.h"


@interface EZBaseQueryWindow () <NSWindowDelegate, NSToolbarDelegate>

@end

@implementation EZBaseQueryWindow

- (instancetype)initWithWindowType:(EZWindowType)type {
    BOOL usesNonactivatingPanel = type != EZWindowTypeMain;
    NSWindowStyleMask style;
    if (usesNonactivatingPanel) {
        // Use a borderless resizable panel for floating query windows so macOS 26+ titled window
        // chrome does not inflate the outer corner radius beyond the compact card layout.
        style = NSWindowStyleMaskBorderless | NSWindowStyleMaskResizable | NSWindowStyleMaskNonactivatingPanel;
    } else {
        style = NSWindowStyleMaskTitled | NSWindowStyleMaskResizable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskClosable;
    }

    CGRect frame = [EZLayoutManager.shared windowFrameWithType:type];

    if (self = [super initWithContentRect:frame styleMask:style backing:NSBackingStoreBuffered defer:YES]) {
        self.windowType = type;

        self.floatingPanel = usesNonactivatingPanel;
        self.hidesOnDeactivate = NO;
        if (usesNonactivatingPanel) {
            self.collectionBehavior |= NSWindowCollectionBehaviorTransient | NSWindowCollectionBehaviorIgnoresCycle;
        }
        self.movableByWindowBackground = YES;
        self.level = NSNormalWindowLevel;
        self.delegate = self;

        if (usesNonactivatingPanel) {
            self.opaque = NO;
            self.backgroundColor = NSColor.clearColor;
            self.hasShadow = YES;
        } else {
            self.titlebarAppearsTransparent = YES;
            self.titleVisibility = NSWindowTitleHidden;

            // !!!: must set backgroundColor
            [self executeLight:^(NSWindow *window) {
                window.backgroundColor = [NSColor ez_mainViewBgLightColor];
            } dark:^(NSWindow *window) {
                window.backgroundColor = [NSColor ez_mainViewBgDarkColor];
            }];
        }

        [self setupUI];
    }
    return self;
}

- (void)setupUI {
    BOOL usesBorderlessPanel = self.windowType != EZWindowTypeMain;
    if (usesBorderlessPanel) {
        self.titleBar = [[EZTitlebar alloc] initWithFrame:CGRectMake(0, 0, self.width, EZTitlebarHeight_28)];
        [self.contentView addSubview:self.titleBar];
        [self.titleBar mas_makeConstraints:^(MASConstraintMaker *make) {
            make.top.left.right.equalTo(self.contentView);
            make.height.mas_equalTo(EZTitlebarHeight_28);
        }];
    } else {
        // On Xcode 16 and before, the titleView is the subviews[1] object
        // On Xcode 26, the titleView is the subviews[2] object
        // But they are all the lastObject of the subviews array.
        // So we use lastObject to get the titleView.
        NSView *themeView = self.contentView.superview;
        NSView *titleView = themeView.subviews.lastObject;

        self.titleBar = [[EZTitlebar alloc] initWithFrame:CGRectMake(0, 0, self.width, 30)];
        [titleView addSubview:self.titleBar];
        [self.titleBar mas_makeConstraints:^(MASConstraintMaker *make) {
            make.edges.equalTo(titleView);
        }];
    }

    mm_weakify(self);
    self.titleBar.menuActionBlock = ^(EZTitlebarQuickAction action) {
        mm_strongify(self);
        [self.queryViewController receiveTitlebarAction:action];
    };
}


#pragma mark - Setter

- (void)setWindowType:(EZWindowType)windowType {
    _windowType = windowType;
    
    EZBaseQueryViewController *viewController = [[EZBaseQueryViewController alloc] initWithWindowType:windowType];
    self.queryViewController = viewController;
}

- (void)setQueryViewController:(EZBaseQueryViewController *)viewController {
    _queryViewController = viewController;
    
    viewController.baseQueryWindow = self;
    self.contentViewController = viewController;
}

- (void)setPin:(BOOL)pin {
    [self updateWindowLevel:pin];
    self.titleBar.pin = pin;
}

- (void)updateWindowLevel:(BOOL)pin {
    _pin = pin;

    // !!!: Do not use kCGMaximumWindowLevel, otherwise it will obscure the tooltip.
    NSWindowLevel level = pin ? kCGUtilityWindowLevel : kCGNormalWindowLevel;
    self.level = level;
}

#pragma mark - Rewrite

- (BOOL)canBecomeKeyWindow {
    return YES;
}

- (BOOL)canBecomeMainWindow {
    return YES;
}

- (BOOL)validateUserInterfaceItem:(id<NSValidatedUserInterfaceItem>)item {
    if (self.windowType != EZWindowTypeMain && item.action == @selector(performClose:)) {
        return YES;
    }
    return [super validateUserInterfaceItem:item];
}

- (void)performClose:(id)sender {
    if (self.windowType != EZWindowTypeMain) {
        if ([self windowShouldClose:self]) {
            [EZWindowManager.shared closeFloatingWindow:self.windowType];
        }
        return;
    }
    [super performClose:sender];
}

- (NSTimeInterval)animationResizeTime:(NSRect)newFrame {
    return EZUpdateTableViewRowHeightAnimationDuration;
}


- (void)dealloc {
    MMLogInfo(@"dealloc query window: %@", self);
}

#pragma mark - NSWindowDelegate, NSNotification

- (void)windowDidBecomeKey:(NSNotification *)notification {
    //    MMLogInfo(@"windowDidBecomeKey: %@", self);
    
    // We need to update the window type when the window becomes the key window.
    [EZWindowManager.shared updateFloatingWindowType:self.windowType isShowing:YES];
    
    if (self.didBecomeKeyWindowBlock) {
        self.didBecomeKeyWindowBlock();
    }
}

- (void)windowWillClose:(NSNotification *)notification {
    [self.queryViewController cancelAutoQuery];
}

- (void)windowDidResignKey:(NSNotification *)notification {
    //    MMLogInfo(@"windowDidResignKey: %@", self);
    
    // Close floating window when losing focus if it's not pinned or main window.
    [EZWindowManager.shared closeFloatingWindowIfNotPinned:self.windowType exceptWindowType:EZWindowTypeMain];
}

- (void)windowDidResize:(NSNotification *)aNotification {
    MMLog(@"windowDidResize: %@, windowType: %ld", @(self.frame), self.windowType);

    [[EZLayoutManager shared] updateWindowFrame:self];
    if (!self.isOpaque && self.inLiveResize) {
        [self invalidateShadow];
    }

    if (self.resizeWindowBlock) {
        self.resizeWindowBlock();
    }

    if (self.queryViewController.resizeWindowBlock) {
        self.queryViewController.resizeWindowBlock();
    }
}

- (void)windowDidEndLiveResize:(NSNotification *)notification {
    if (!self.isOpaque) {
        [self invalidateShadow];
    }
}

- (void)windowDidMove:(NSNotification *)notification {
    [[EZLayoutManager shared] updateWindowFrame:self];
}

- (BOOL)windowShouldClose:(NSWindow *)sender {
    return YES;
}

// Window is hidden or showing.
- (void)windowDidChangeOcclusionState:(NSNotification *)notification {
    //    MMLogInfo(@"window Did Change Occlusion State");
    
    // Window is obscured
    if (self.occlusionState != NSWindowOcclusionStateVisible) {
        
    }
}

@end
