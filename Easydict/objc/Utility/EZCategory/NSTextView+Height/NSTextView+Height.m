//
//  NSTextView+AutoHeight.m
//  Easydict
//
//  Created by tisfeng on 2022/11/7.
//  Copyright © 2022 izual. All rights reserved.
//

#import "NSTextView+Height.h"

@implementation NSTextView (Height)

- (CGSize)ez_getTextViewSize {
    CGSize size = [self getTextContainerSize];
    size.width += self.textContainerInset.width * 2;
    size.height += self.textContainerInset.height * 2;
    return size;
}

/// One line height
- (CGFloat)ez_getTextViewHeight {
    CGSize size = [self ez_getTextViewSize];
    return size.height;
}

- (CGFloat)ez_getTextViewHeightDesignatedWidth:(CGFloat)width {
    CGSize textContainerInset = self.textContainerInset;
    CGFloat renderWidth = width - textContainerInset.width * 2;
    if (renderWidth <= 0) {
        return textContainerInset.height * 2;
    }

    // Standalone labels can measure directly through their attached TextKit stack
    // instead of cloning NSTextStorage and NSLayoutManager on every streaming tick.
    if (!self.enclosingScrollView && self.layoutManager && self.textContainer && self.textStorage) {
        NSTextContainer *textContainer = self.textContainer;
        NSLayoutManager *layoutManager = self.layoutManager;
        if (self.frame.size.width > 0 &&
            !textContainer.heightTracksTextView &&
            fabs(textContainer.containerSize.width - renderWidth) < 0.01) {
            [layoutManager glyphRangeForTextContainer:textContainer];
            CGFloat usedHeight = ceil([layoutManager usedRectForTextContainer:textContainer].size.height);
            return usedHeight + textContainerInset.height * 2;
        }

        BOOL oldTracksWidth = textContainer.widthTracksTextView;
        BOOL oldTracksHeight = textContainer.heightTracksTextView;
        CGSize oldContainerSize = textContainer.containerSize;
        textContainer.widthTracksTextView = NO;
        textContainer.heightTracksTextView = NO;
        textContainer.containerSize = CGSizeMake(renderWidth, CGFLOAT_MAX);
        [layoutManager glyphRangeForTextContainer:textContainer];
        CGFloat usedHeight = ceil([layoutManager usedRectForTextContainer:textContainer].size.height);
        textContainer.widthTracksTextView = oldTracksWidth;
        textContainer.heightTracksTextView = oldTracksHeight;
        if (self.frame.size.width > 0 && oldTracksWidth) {
            textContainer.containerSize = oldContainerSize;
        }
        return usedHeight + textContainerInset.height * 2;
    }

    CGFloat height = [self getTextContainerHeightDesignatedWidth:renderWidth];
    height += textContainerInset.height * 2;
    
    return height;
}


#pragma mark - Private

- (CGSize)getTextContainerSize {
    return [self getTextContainerSize:CGSizeMake(CGFLOAT_MAX, CGFLOAT_MAX)];
}

- (CGFloat)getTextContainerWidth {
    return [self getTextContainerSize].width;
}

- (CGFloat)getTextContainerHeightDesignatedWidth:(CGFloat)width {
    return [self getTextContainerSize:CGSizeMake(width, CGFLOAT_MAX)].height;
}

- (CGSize)getTextContainerSize:(CGSize)designatedSize {
    if (!designatedSize.width || !designatedSize.height) {
        return CGSizeZero;
    }

    NSTextContainer *textContainer = [[NSTextContainer alloc] initWithContainerSize:designatedSize];
    textContainer.lineFragmentPadding = self.textContainer.lineFragmentPadding;
    
    NSLayoutManager *layoutManager = [[NSLayoutManager alloc] init];
    [layoutManager addTextContainer:textContainer];
    
    NSTextStorage *textStorage = [[NSTextStorage alloc] initWithAttributedString:self.attributedString];
    [textStorage addLayoutManager:layoutManager];
    
    [layoutManager glyphRangeForTextContainer:textContainer];
    CGSize size = [layoutManager usedRectForTextContainer:textContainer].size;
    
    CGSize ceilSize = CGSizeMake(ceil(size.width), ceil(size.height));
    
    return ceilSize;
}

@end
