package com.noop.ui

import com.noop.ble.LiveState
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Test

class LiveScreenCopyTest {

    @Test
    fun encryptedBondCopyUsesUserFacingSecureLinkLanguage() {
        val live = LiveState(encryptedBond = true)

        val summary = signalTrustSummary(live, activeConnection = true)
        val detail = connectionModeDetail(live, activeConnection = true)

        assertEquals("Secure link active. History sync and strap controls are available.", summary)
        assertEquals("Strap stream is active.", detail)
        assertFalse(summary.contains("Encrypted stream"))
        assertFalse(detail.contains("Full strap stream"))
    }

    @Test
    fun partialStreamCopyStillNamesHeartRateOnlyState() {
        val live = LiveState(encryptedBond = false)

        assertEquals(
            "Live heart rate is flowing; pairing unlocks strap controls.",
            signalTrustSummary(live, activeConnection = true),
        )
        assertEquals("Heart rate stream is active.", connectionModeDetail(live, activeConnection = true))
    }
}
