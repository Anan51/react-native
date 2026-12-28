/*
 * Copyright (c) Meta Platforms, Inc. and affiliates.
 *
 * This source code is licensed under the MIT license found in the
 * LICENSE file in the root directory of this source tree.
 */

#import "RCTTextInputDelegateStub.h"

@implementation RCTTextInputDelegateStub

- (BOOL)textInputShouldBeginEditing
{
  return YES;
}

- (void)textInputDidBeginEditing
{
}

- (BOOL)textInputShouldEndEditing
{
  return YES;
}

- (void)textInputDidEndEditing
{
}

- (BOOL)textInputShouldReturn
{
  return NO;
}

- (void)textInputDidReturn
{
}

- (BOOL)textInputShouldSubmitOnReturn
{
  return NO;
}

- (NSString *)textInputShouldChangeText:(NSString *)text inRange:(NSRange)range
{
  self.shouldChangeCount++;
  return self.replacementText ?: text;
}

- (void)textInputDidChange
{
  self.changeCount++;
}

- (void)textInputDidChangeSelection
{
  self.selectionChangeCount++;
}

@end
