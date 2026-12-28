/*
 * Copyright (c) Meta Platforms, Inc. and affiliates.
 *
 * This source code is licensed under the MIT license found in the
 * LICENSE file in the root directory of this source tree.
 */

#import <React/RCTBackedTextInputDelegate.h>

@interface RCTTextInputDelegateStub : NSObject <RCTBackedTextInputDelegate>

@property (nonatomic, copy) NSString *replacementText;
@property (nonatomic, assign) NSInteger shouldChangeCount;
@property (nonatomic, assign) NSInteger changeCount;
@property (nonatomic, assign) NSInteger selectionChangeCount;

@end
