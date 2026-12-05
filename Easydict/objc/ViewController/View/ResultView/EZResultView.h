//
//  EZResultView.h
//  Easydict
//
//  Created by tisfeng on 2022/11/9.
//  Copyright © 2022 izual. All rights reserved.
//

#import <Cocoa/Cocoa.h>
#import "EZWordResultView.h"

@class EZQueryResult;
@class EZQueryService;

NS_ASSUME_NONNULL_BEGIN

static const CGFloat EZResultViewMiniHeight = 30;

// ???: If don't inherit from NSTableRowView, NSTextField in cell cannot selectable.
@interface EZResultView : NSView

@property (nonatomic, strong) EZQueryResult *result;
@property (nonatomic, strong) EZQueryService *service;

@property (nonatomic, strong) EZWordResultView *wordResultView;
@property (nonatomic, assign, readonly) BOOL isStreamingPresentationActive;


@property (nonatomic, copy) void (^clickArrowBlock)(EZQueryResult *result);
@property (nonatomic, copy) void (^retryBlock)(EZQueryResult *result);

@property (nonatomic, copy) void (^queryTextBlock)(NSString *word);
@property (nonatomic, copy, nullable) void (^streamingHeightDidChangeBlock)(EZQueryResult *result);

- (void)updateLoadingAnimation;
- (void)updateExpandedState;

/// Updates an active streaming result in place when the existing subview hierarchy can be reused.
- (BOOL)updateStreamingResultIfPossible:(EZQueryResult *)result;

@end

NS_ASSUME_NONNULL_END
