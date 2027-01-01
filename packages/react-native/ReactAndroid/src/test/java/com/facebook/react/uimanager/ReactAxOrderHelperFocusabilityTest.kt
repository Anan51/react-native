/*
 * Copyright (c) Meta Platforms, Inc. and affiliates.
 *
 * This source code is licensed under the MIT license found in the
 * LICENSE file in the root directory of this source tree.
 */

package com.facebook.react.uimanager

import android.util.DisplayMetrics
import android.view.View
import com.facebook.drawee.backends.pipeline.Fresco
import com.facebook.react.R
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.bridge.ReactTestHelper.createTestReactApplicationContext
import com.facebook.react.internal.featureflags.ReactNativeFeatureFlags
import com.facebook.react.internal.featureflags.ReactNativeFeatureFlagsForTests
import com.facebook.react.views.image.ReactImageManager
import com.facebook.react.views.scroll.ReactNestedScrollView
import com.facebook.react.views.scroll.ReactNestedScrollViewManager
import com.facebook.react.views.scroll.ReactScrollViewManager
import com.facebook.react.views.text.PreparedLayoutTextView
import com.facebook.react.views.text.PreparedLayoutTextViewManager
import com.facebook.react.views.text.ReactTextViewManager
import com.facebook.react.views.view.ReactViewManager
import com.facebook.soloader.SoLoader
import com.facebook.testutils.shadows.ShadowSoLoader
import org.assertj.core.api.Assertions.assertThat
import org.junit.After
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(shadows = [ShadowSoLoader::class])
class ReactAxOrderHelperFocusabilityTest {

  private lateinit var context: ReactApplicationContext
  private lateinit var themedContext: ThemedReactContext

  @Before
  fun setUp() {
    ReactNativeFeatureFlagsForTests.setUp()
    SoLoader.setInTestMode()
    context = createTestReactApplicationContext()
    themedContext = ThemedReactContext(context, context, null, -1)
    Fresco.initialize(context)
    DisplayMetricsHolder.setScreenDisplayMetrics(DisplayMetrics())
  }

  @After
  fun tearDown() {
    DisplayMetricsHolder.setScreenDisplayMetrics(null)
    ReactNativeFeatureFlags.dangerouslyReset()
  }

  @Test
  fun textAccessibleChangeWhileHeldIsRestored() {
    val manager = ReactTextViewManager()
    val view = manager.createViewInstance(themedContext)
    manager.setAccessible(view, false)

    hold(view)
    manager.setAccessible(view, true)
    assertThat(view.isFocusable).isFalse()

    ReactAxOrderHelper.restoreFocusability(view)
    assertThat(view.isFocusable).isTrue()
  }

  @Test
  fun preparedLayoutTextAccessibleChangeWhileHeldIsRestored() {
    val manager = PreparedLayoutTextViewManager()
    val view = PreparedLayoutTextView(themedContext)
    manager.setAccessible(view, false)

    hold(view)
    manager.setAccessible(view, true)
    assertThat(view.isFocusable).isFalse()

    ReactAxOrderHelper.cleanUpAxOrder(view)
    assertThat(view.isFocusable).isTrue()
  }

  @Test
  fun imageAccessibleChangeWhileHeldIsRestored() {
    val manager = ReactImageManager()
    val view = manager.createViewInstance(themedContext)
    manager.setAccessible(view, false)

    hold(view)
    manager.setAccessible(view, true)
    assertThat(view.isFocusable).isFalse()

    ReactAxOrderHelper.restoreFocusability(view)
    assertThat(view.isFocusable).isTrue()
  }

  @Test
  fun scrollViewScrollEnabledChangeWhileHeldIsRestored() {
    val manager = ReactScrollViewManager()
    val view = manager.createViewInstance(themedContext)
    manager.setScrollEnabled(view, false)

    hold(view)
    manager.setScrollEnabled(view, true)
    assertThat(view.isFocusable).isFalse()

    ReactAxOrderHelper.restoreFocusability(view)
    assertThat(view.isFocusable).isTrue()
  }

  @Test
  fun nestedScrollViewScrollEnabledChangeWhileHeldIsRestored() {
    val manager = ReactNestedScrollViewManager()
    val view = ReactNestedScrollView(themedContext)
    manager.setScrollEnabled(view, false)

    hold(view)
    manager.setScrollEnabled(view, true)
    assertThat(view.isFocusable).isFalse()

    ReactAxOrderHelper.cleanUpAxOrder(view)
    assertThat(view.isFocusable).isTrue()
  }

  @Test
  fun heldViewKeepsUpdatedFocusabilityWhenTheOrderReapplies() {
    val manager = ReactTextViewManager()
    val view = manager.createViewInstance(themedContext)
    manager.setAccessible(view, false)

    hold(view)
    manager.setAccessible(view, true)
    ReactAxOrderHelper.restoreFocusability(view)
    hold(view)
    ReactAxOrderHelper.restoreFocusability(view)

    assertThat(view.isFocusable).isTrue()
  }

  @Test
  fun textAccessibleChangeAfterTheOrderReleasesUpdatesFocusability() {
    val manager = ReactTextViewManager()
    val view = manager.createViewInstance(themedContext)
    manager.setAccessible(view, false)

    hold(view)
    ReactAxOrderHelper.restoreFocusability(view)
    manager.setAccessible(view, true)

    assertThat(view.isFocusable).isTrue()
  }

  @Test
  fun textAccessibleChangeWithoutAnOrderUpdatesFocusability() {
    val manager = ReactTextViewManager()
    val view = manager.createViewInstance(themedContext)

    manager.setAccessible(view, true)
    assertThat(view.isFocusable).isTrue()

    manager.setAccessible(view, false)
    assertThat(view.isFocusable).isFalse()
  }

  @Test
  fun imageAccessibleChangeWithoutAnOrderUpdatesFocusability() {
    val manager = ReactImageManager()
    val view = manager.createViewInstance(themedContext)

    manager.setAccessible(view, true)
    assertThat(view.isFocusable).isTrue()

    manager.setAccessible(view, false)
    assertThat(view.isFocusable).isFalse()
  }

  @Test
  fun scrollViewScrollEnabledChangeWithoutAnOrderUpdatesFocusability() {
    val manager = ReactScrollViewManager()
    val view = manager.createViewInstance(themedContext)

    manager.setScrollEnabled(view, false)
    assertThat(view.isFocusable).isFalse()

    manager.setScrollEnabled(view, true)
    assertThat(view.isFocusable).isTrue()
  }

  @Test
  fun viewAccessibleChangeWithoutAnOrderUpdatesFocusability() {
    val manager = ReactViewManager()
    val view = manager.createViewInstance(themedContext)

    manager.setAccessible(view, true)
    assertThat(view.isFocusable).isTrue()

    manager.setAccessible(view, false)
    assertThat(view.isFocusable).isFalse()
  }

  private fun hold(view: View) {
    ReactAxOrderHelper.disableFocusForSubtree(view, mutableListOf<String>())
    assertThat(view.getTag(R.id.original_focusability)).isNotNull()
    assertThat(view.isFocusable).isFalse()
  }
}
