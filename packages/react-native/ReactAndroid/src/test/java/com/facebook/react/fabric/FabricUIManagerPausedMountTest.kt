/*
 * Copyright (c) Meta Platforms, Inc. and affiliates.
 *
 * This source code is licensed under the MIT license found in the
 * LICENSE file in the root directory of this source tree.
 */

@file:Suppress("DEPRECATION")

package com.facebook.react.fabric

import android.os.Looper
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.bridge.ReactTestHelper
import com.facebook.react.fabric.mounting.MountItemDispatcher
import com.facebook.react.fabric.mounting.MountingManager
import com.facebook.react.fabric.mounting.mountitems.MountItem
import com.facebook.react.internal.featureflags.ReactNativeFeatureFlags
import com.facebook.react.internal.featureflags.ReactNativeFeatureFlagsDefaults
import com.facebook.react.internal.featureflags.ReactNativeFeatureFlagsForTests
import com.facebook.react.modules.core.ReactChoreographer
import com.facebook.react.uimanager.GuardedFrameCallback
import com.facebook.react.uimanager.ViewManagerRegistry
import com.facebook.testutils.fakes.FakeBatchEventDispatchedListener
import com.facebook.testutils.shadows.ShadowFabricUIManagerBinding
import com.facebook.testutils.shadows.ShadowNativeLoader
import com.facebook.testutils.shadows.ShadowPerformanceTracer
import com.facebook.testutils.shadows.ShadowSoLoader
import org.assertj.core.api.Assertions.assertThat
import org.junit.After
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.kotlin.mock
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.shadow.api.Shadow
import org.robolectric.util.ReflectionHelpers

/**
 * While the host is paused, Fabric must keep applying mount items. Otherwise commits that continue
 * in the background accumulate without bound (each batch holds text [PreparedLayout] state) and the
 * process eventually crashes.
 */
@RunWith(RobolectricTestRunner::class)
@Config(
    shadows =
        [
            ShadowSoLoader::class,
            ShadowNativeLoader::class,
            ShadowPerformanceTracer::class,
            ShadowFabricUIManagerBinding::class,
        ],
)
class FabricUIManagerPausedMountTest {

  private lateinit var reactContext: ReactApplicationContext
  private lateinit var underTest: FabricUIManager
  private var originalChoreographer: ReactChoreographer? = null

  private val dispatcher: MountItemDispatcher
    get() = ReflectionHelpers.getField(underTest, "mMountItemDispatcher")

  private val frameCallback: GuardedFrameCallback
    get() = ReflectionHelpers.getField(underTest, "mDispatchUIFrameCallback")

  @Before
  fun setup() {
    ReactNativeFeatureFlagsForTests.setUp()
    reactContext = ReactTestHelper.createTestReactApplicationContext()
    originalChoreographer = ReactChoreographer.overrideInstanceForTest(mock())
  }

  @After
  fun tearDown() {
    if (::underTest.isInitialized) {
      underTest.onHostPause()
      shadowOf(Looper.getMainLooper()).idle()
    }
    originalChoreographer?.let { ReactChoreographer.overrideInstanceForTest(it) }
    ReactNativeFeatureFlags.dangerouslyReset()
  }

  @Test
  fun pausedHost_repeatedMountItems_areAppliedWithoutAccumulating() {
    startUiManager()
    underTest.onHostPause()

    val executed = mutableListOf<Int>()
    val updateCount = 200
    runOnBackgroundThread {
      repeat(updateCount) { index -> dispatcher.addMountItem(recordingMountItem(index, executed)) }
    }
    shadowOf(Looper.getMainLooper()).idle()

    assertThat(executed).containsExactlyElementsOf(0 until updateCount)
    assertThat(dispatcher.hasPendingItems()).isFalse()
  }

  @Test
  fun pausedHost_finalMountItem_isVisibleAfterResume() {
    startUiManager()
    underTest.onHostPause()

    val executed = mutableListOf<String>()
    runOnBackgroundThread {
      dispatcher.addMountItem(recordingMountItem("tick-1", executed))
      dispatcher.addMountItem(recordingMountItem("tick-2", executed))
      dispatcher.addMountItem(recordingMountItem("tick-final", executed))
    }
    shadowOf(Looper.getMainLooper()).idle()

    assertThat(executed).containsExactly("tick-1", "tick-2", "tick-final")

    underTest.onHostResume()
    runOnBackgroundThread { dispatcher.addMountItem(recordingMountItem("after-resume", executed)) }
    frameCallback.doFrame(System.nanoTime())

    assertThat(executed).containsExactly("tick-1", "tick-2", "tick-final", "after-resume")
    assertThat(dispatcher.hasPendingItems()).isFalse()
  }

  @Test
  fun pausedHost_uiThreadMountItem_isAppliedAsynchronously() {
    startUiManager()
    underTest.onHostPause()
    shadowOf(Looper.getMainLooper()).idle()

    val executed = mutableListOf<String>()
    dispatcher.addMountItem(recordingMountItem("ui-thread", executed))

    assertThat(executed).isEmpty()

    shadowOf(Looper.getMainLooper()).idle()

    assertThat(executed).containsExactly("ui-thread")
    assertThat(dispatcher.hasPendingItems()).isFalse()
  }

  @Test
  fun pausedHost_mountException_isHandledWithoutCrashing() {
    startUiManager()
    underTest.onHostPause()
    shadowOf(Looper.getMainLooper()).idle()

    dispatcher.addMountItem(
        object : MountItem {
          override fun execute(mountingManager: MountingManager) {
            throw RuntimeException("mount failed while paused")
          }

          override fun getSurfaceId(): Int = 1
        },
    )
    shadowOf(Looper.getMainLooper()).idle()

    assertThat(ReflectionHelpers.getField<Boolean>(frameCallback, "mIsMountingEnabled")).isFalse()
  }

  @Test
  fun pausedHost_pullModel_repeatedTransactions_arePulledWithoutAccumulating() {
    ReactNativeFeatureFlags.dangerouslyReset()
    ReactNativeFeatureFlagsForTests.setUp()
    ReactNativeFeatureFlags.override(
        object : ReactNativeFeatureFlagsDefaults() {
          override fun enableMountingCoordinatorPullModelAndroid(): Boolean = true
        },
    )
    startUiManager()

    val binding = FabricUIManagerBinding()
    val shadowBinding: ShadowFabricUIManagerBinding = Shadow.extract(binding)
    underTest.setBinding(binding)

    var committedRevision = 0
    var pulledRevision = 0
    val mountedRevisions = mutableListOf<Int>()
    shadowBinding.onPull = {
      if (committedRevision != pulledRevision) {
        mountedRevisions.add(committedRevision)
        pulledRevision = committedRevision
      }
    }

    underTest.onHostPause()

    val commitCount = 200
    runOnBackgroundThread {
      repeat(commitCount) {
        committedRevision++
        underTest.onTransactionAvailable(1)
      }
    }
    shadowOf(Looper.getMainLooper()).idle()

    // Repeated commits while paused collapse into a pull of the latest revision.
    assertThat(mountedRevisions).containsExactly(commitCount)
    assertThat(dispatcher.hasPendingItems()).isFalse()

    underTest.onHostResume()
    committedRevision++
    underTest.onTransactionAvailable(1)
    shadowOf(Looper.getMainLooper()).idle()

    assertThat(mountedRevisions.last()).isEqualTo(commitCount + 1)
  }

  private fun startUiManager() {
    underTest =
        FabricUIManager(
            reactContext,
            ViewManagerRegistry(emptyList()),
            FakeBatchEventDispatchedListener(),
        )
    underTest.onHostResume()
  }

  private fun runOnBackgroundThread(block: () -> Unit) {
    var error: Throwable? = null
    val thread = Thread {
      try {
        block()
      } catch (t: Throwable) {
        error = t
      }
    }
    thread.start()
    thread.join()
    error?.let { throw it }
  }

  private fun <T : Any> recordingMountItem(label: T, executed: MutableList<T>) =
      object : MountItem {
        override fun execute(mountingManager: MountingManager) {
          executed.add(label)
        }

        override fun getSurfaceId(): Int = 1
      }
}
