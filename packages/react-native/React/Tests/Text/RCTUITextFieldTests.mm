/*
 * Copyright (c) Meta Platforms, Inc. and affiliates.
 *
 * This source code is licensed under the MIT license found in the
 * LICENSE file in the root directory of this source tree.
 */

#import <React/RCTBackedTextInputDelegate.h>
#import <React/RCTUITextField.h>
#import <XCTest/XCTest.h>

static NSParagraphStyle *RCTPlaceholderParagraphStyle(RCTUITextField *textField)
{
  return [textField.attributedPlaceholder attribute:NSParagraphStyleAttributeName atIndex:0 effectiveRange:NULL];
}

@interface RCTUITextFieldChangeDelegateStub : NSObject <RCTBackedTextInputDelegate>
@property (nonatomic, assign) NSInteger changeCount;
@end

@implementation RCTUITextFieldChangeDelegateStub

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
  return text;
}

- (void)textInputDidChange
{
  self.changeCount++;
}

- (void)textInputDidChangeSelection
{
}

@end

@interface RCTUITextFieldTests : XCTestCase
@end

@implementation RCTUITextFieldTests

- (void)testPlaceholderDropsLineHeightRemovedFromTextAttributes
{
  NSMutableParagraphStyle *lineHeightParagraphStyle = [NSMutableParagraphStyle new];
  lineHeightParagraphStyle.minimumLineHeight = 34;
  lineHeightParagraphStyle.maximumLineHeight = 34;
  RCTUITextField *textField = [RCTUITextField new];
  textField.placeholder = @"Search";
  textField.defaultTextAttributes = @{
    NSFontAttributeName : [UIFont systemFontOfSize:17],
    NSParagraphStyleAttributeName : lineHeightParagraphStyle,
  };

  textField.defaultTextAttributes = @{NSFontAttributeName : [UIFont systemFontOfSize:17]};

  NSParagraphStyle *paragraphStyle = RCTPlaceholderParagraphStyle(textField);
  XCTAssertNotNil(paragraphStyle);
  XCTAssertEqual(paragraphStyle.minimumLineHeight, 0);
  XCTAssertEqual(paragraphStyle.maximumLineHeight, 0);
  XCTAssertEqual(paragraphStyle.lineBreakMode, NSLineBreakByTruncatingTail);
}

- (void)testPlaceholderKeepsParagraphStyleFromTextAttributes
{
  NSMutableParagraphStyle *paragraphStyle = [NSMutableParagraphStyle new];
  paragraphStyle.alignment = NSTextAlignmentCenter;
  RCTUITextField *textField = [RCTUITextField new];
  textField.placeholder = @"Search";

  textField.defaultTextAttributes = @{
    NSFontAttributeName : [UIFont systemFontOfSize:17],
    NSParagraphStyleAttributeName : paragraphStyle,
  };

  XCTAssertEqual(RCTPlaceholderParagraphStyle(textField).alignment, NSTextAlignmentCenter);
}

- (void)testClearingTextViaSetTextDeliversChange
{
  RCTUITextField *textField = [RCTUITextField new];
  RCTUITextFieldChangeDelegateStub *delegate = [RCTUITextFieldChangeDelegateStub new];
  textField.textInputDelegate = delegate;
  textField.attributedText = [[NSAttributedString alloc] initWithString:@"StrongPassword1!"];

  XCTAssertEqual(delegate.changeCount, 0);

  // `text` is unavailable on the backed protocol; UIKit still clears via `-[UITextField setText:]`.
  [(UITextField *)textField setText:@""];

  XCTAssertEqualObjects(textField.attributedText.string, @"");
  XCTAssertEqual(delegate.changeCount, 1);
}

- (void)testClearingTextViaSetTextNilDeliversChange
{
  RCTUITextField *textField = [RCTUITextField new];
  RCTUITextFieldChangeDelegateStub *delegate = [RCTUITextFieldChangeDelegateStub new];
  textField.textInputDelegate = delegate;
  textField.attributedText = [[NSAttributedString alloc] initWithString:@"StrongPassword1!"];

  [(UITextField *)textField setText:nil];

  XCTAssertEqualObjects(textField.attributedText.string, @"");
  XCTAssertEqual(delegate.changeCount, 1);
}

- (void)testClearingAlreadyEmptyFieldDoesNotDeliverChange
{
  RCTUITextField *textField = [RCTUITextField new];
  RCTUITextFieldChangeDelegateStub *delegate = [RCTUITextFieldChangeDelegateStub new];
  textField.textInputDelegate = delegate;

  [(UITextField *)textField setText:@""];

  XCTAssertEqual(delegate.changeCount, 0);
}

- (void)testProgrammaticAttributedTextUpdatesDoNotDeliverChange
{
  RCTUITextField *textField = [RCTUITextField new];
  RCTUITextFieldChangeDelegateStub *delegate = [RCTUITextFieldChangeDelegateStub new];
  textField.textInputDelegate = delegate;

  textField.attributedText = [[NSAttributedString alloc] initWithString:@"value"];
  XCTAssertEqual(delegate.changeCount, 0);

  textField.attributedText = [[NSAttributedString alloc] initWithString:@"updated"];
  XCTAssertEqual(delegate.changeCount, 0);

  textField.attributedText = [[NSAttributedString alloc] initWithString:@""];
  XCTAssertEqualObjects(textField.attributedText.string, @"");
  XCTAssertEqual(delegate.changeCount, 0);

  textField.attributedText = [[NSAttributedString alloc] initWithString:@"value"];
  textField.attributedText = nil;
  XCTAssertEqualObjects(textField.attributedText.string, @"");
  XCTAssertEqual(delegate.changeCount, 0);
}

- (void)testSecureTextEntryToggleDoesNotDeliverChange
{
  RCTUITextField *textField = [RCTUITextField new];
  RCTUITextFieldChangeDelegateStub *delegate = [RCTUITextFieldChangeDelegateStub new];
  textField.textInputDelegate = delegate;
  textField.attributedText = [[NSAttributedString alloc] initWithString:@"secret"];

  textField.secureTextEntry = YES;
  textField.secureTextEntry = NO;

  XCTAssertEqualObjects(textField.attributedText.string, @"secret");
  XCTAssertEqual(delegate.changeCount, 0);
}

@end
