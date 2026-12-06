//
//  EZCommonResultView.h
//  Easydict
//
//  Created by tisfeng on 2022/11/9.
//  Copyright © 2022 izual. All rights reserved.
//

#import <Cocoa/Cocoa.h>
#import <WebKit/WebKit.h>

@class EZQueryResult;
@class EZQueryService;

NS_ASSUME_NONNULL_BEGIN

@interface EZWordResultView : NSView <WKNavigationDelegate>

@property (nonatomic, assign, readonly) CGFloat viewHeight;
@property (nonatomic, assign, readonly) CGFloat targetViewHeight;
@property (nonatomic, assign, readonly) BOOL isStreamingPresentationActive;
@property (nonatomic, assign, readonly) BOOL hasPendingStreamingHeightTransition;
@property (nonatomic, assign, readonly) BOOL isStreamingToolbarHidden;
@property (nonatomic, strong, readonly) EZQueryResult *result;
@property (nonatomic, strong) EZQueryService *service;
@property (nonatomic, strong, nullable) WKWebView *webView;
@property (nonatomic, strong, readonly) NSButton *replaceTextButton;


@property (nonatomic, copy) void (^queryTextBlock)(NSString *word);

@property (nonatomic, copy) void (^updateViewHeightBlock)(CGFloat viewHeight);

@property (nonatomic, copy, nullable) void (^streamingContentHeightDidChangeBlock)(CGFloat viewHeight);

@property (nonatomic, copy) void (^didFinishLoadingHTMLBlock)(void);

- (void)refreshWithResult:(EZQueryResult *)result;

/// Updates plain or Markdown streaming text in place when the existing subview structure matches `result`.
- (BOOL)updateStreamingResultInPlace:(EZQueryResult *)result;

/// Advances `viewHeight` smoothly toward `targetViewHeight` using velocity-capped SmoothDamp.
- (BOOL)stepStreamingHeightWithDeltaTime:(CFTimeInterval)deltaTime
                              smoothTime:(CGFloat)smoothTime
                                maxSpeed:(CGFloat)maxSpeed;

/// Snaps `viewHeight` immediately to `targetViewHeight` and clears any height smoothing velocity.
- (BOOL)snapStreamingHeightToTarget;

/// Flushes buffered streaming text and stops any active presentation animation immediately.
- (void)finishStreamingPresentation;

@end

NS_ASSUME_NONNULL_END
