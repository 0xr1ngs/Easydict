//
//  MainTabViewController.h
//  Easydict
//
//  Created by tisfeng on 2022/11/3.
//  Copyright © 2022 izual. All rights reserved.
//

#import <Cocoa/Cocoa.h>
#import "EZLayoutManager.h"
#import "EZTitlebar.h"
#import "EZLanguageModel.h"

@class EZQueryModel;
@class EZQueryResult;
@class EZQueryService;

NS_ASSUME_NONNULL_BEGIN

@interface EZBaseQueryViewController : NSViewController

@property (nonatomic, copy) NSString *inputText;

@property (nonatomic, strong, readonly) EZQueryModel *queryModel;

@property (nonatomic, assign) EZWindowType windowType;
@property (nullable, nonatomic, weak) EZBaseQueryWindow *baseQueryWindow;

@property (nonatomic, strong, readonly) NSArray<EZQueryService *> *services;

@property (nonatomic, copy) void (^resizeWindowBlock)(void);

- (instancetype)initWithWindowType:(EZWindowType)type;

- (void)resetTableView:(nullable void (^)(void))completion;

/// Recreate the query model and rebind dependent managers for background OCR.
- (void)resetQueryModelForBackgroundOCR;

- (void)startQueryText:(nullable NSString *)text actionType:(EZActionType)actionType;
- (void)startOCRImage:(NSImage *)image actionType:(EZActionType)actionType autoQuery:(BOOL)autoQuery;

- (void)retryQueryWithLanguage:(EZLanguage)language;

- (void)clearInput;
- (void)clearAll;

- (void)copyQueryText;

- (void)copyFirstTranslatedText;

/// Returns the first service result only when it belongs to the current query.
- (nullable EZQueryResult *)firstTranslatedResult;

/// Returns the translated text of the first service result, if available.
- (nullable NSString *)firstTranslatedText;

- (void)toggleTranslationLanguages;

- (void)focusInputTextView;

/// Cancel the pending auto-query-while-typing debounce.
- (void)cancelAutoQuery;

- (void)stopPlayingQueryText;
- (void)togglePlayQueryText;
- (void)togglePlayQueryText:(BOOL)playFlag;

/// Detect query text, and update select language cell.
- (void)detectQueryText:(nullable void (^)(NSString *language))completion;

/// Update query text, auto adjust ParagraphStyle.
- (void)updateQueryTextAndParagraphStyle:(NSString *)text actionType:(EZActionType)actionType;

- (void)scrollToEndOfTextView;

- (void)updateCellWithResult:(EZQueryResult *)result reloadData:(BOOL)reloadData;

- (void)disableReplaceTextButton;

- (void)receiveTitlebarAction:(EZTitlebarQuickAction)action;

- (void)updateActionType:(EZActionType)actionType;

/// Discard cached dictionary WebViews when the query window has been idle.
- (void)discardDictionaryWebViews;

/// Computes a safe window frame that anchors top while room exists below, then pins bottom and expands upward.
+ (CGRect)safeExpandedWindowFrameForCurrentFrame:(CGRect)currentFrame
                                    targetHeight:(CGFloat)targetHeight
                                 maxWindowHeight:(CGFloat)maxWindowHeight
                              screenVisibleFrame:(CGRect)screenVisibleFrame;

/// Advances a velocity-capped critically-damped spring toward `targetHeight` without overshoot.
+ (CGFloat)smoothDampHeightFrom:(CGFloat)currentHeight
                             to:(CGFloat)targetHeight
                       velocity:(nullable CGFloat *)velocity
                     smoothTime:(CGFloat)smoothTime
                       maxSpeed:(CGFloat)maxSpeed
                      deltaTime:(CFTimeInterval)deltaTime;

@end

NS_ASSUME_NONNULL_END
