package com.example.soudbar_kiosk_app

import android.bluetooth.*
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.KeyEvent
import androidx.annotation.RequiresApi
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

@RequiresApi(Build.VERSION_CODES.S)
class MainActivity : FlutterActivity() {

    private val CHANNEL = "com.example.soudbar_kiosk_app/bluetooth_a2dp"
    private val KIOSK_CHANNEL = "com.example.soudbar_kiosk_app/kiosk_controls"
    private var bluetoothA2dp: BluetoothA2dp? = null
    private var targetDevice: BluetoothDevice? = null
    private var methodChannel: MethodChannel? = null
    private var kioskControlChannel: MethodChannel? = null
    private val adapter: BluetoothAdapter? = BluetoothAdapter.getDefaultAdapter()

    private val unpairedDevices = mutableListOf<Map<String, String>>()
    private val handler = Handler(Looper.getMainLooper())
    private var blockHardwareButtons = false

    // Scan receiver: collects discovered (unpaired) devices
    private val scanReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            when (intent?.action) {
                BluetoothDevice.ACTION_FOUND -> {
                    val device = intent.getParcelableExtra<BluetoothDevice>(BluetoothDevice.EXTRA_DEVICE)
                    if (device != null) {
                        // Check if device is already paired - if so, skip it
                        val isPaired = adapter?.bondedDevices?.any { it.address == device.address } == true
                        if (isPaired) {
                            return@onReceive // Skip paired devices
                        }
                        
                        val deviceMap = mapOf(
                            "name" to (device.name ?: "Unknown"),
                            "address" to (device.address ?: "")
                        )
                        if (!unpairedDevices.any { it["address"] == deviceMap["address"] }) {
                            unpairedDevices.add(deviceMap)
                            // notify flutter of incremental updates (optional)
                            val payload: HashMap<String, Any> = HashMap()
                            payload["paired"] = getPairedList()
                            payload["unpaired"] = ArrayList(unpairedDevices)
                            payload["connected"] = getConnectedDevices()
                            methodChannel?.invokeMethod("devicesUpdated", payload)
                        }
                    }
                }
            }
        }
    }

    // A2DP connection state receiver (uses your existing approach)
    private val a2dpReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == BluetoothA2dp.ACTION_CONNECTION_STATE_CHANGED) {
                val device = intent.getParcelableExtra<BluetoothDevice>(BluetoothDevice.EXTRA_DEVICE)
                val state = intent.getIntExtra(BluetoothProfile.EXTRA_STATE, -1)
                if (device != null) {
                    // Send real-time A2DP state updates for all devices
                    val stateString = when (state) {
                        BluetoothProfile.STATE_CONNECTED -> "connected"
                        BluetoothProfile.STATE_DISCONNECTED -> "disconnected"
                        BluetoothProfile.STATE_CONNECTING -> "connecting"
                        BluetoothProfile.STATE_DISCONNECTING -> "disconnecting"
                        else -> "unknown"
                    }
                    
                    // Send detailed A2DP state event
                    sendA2dpEvent(stateString, device.address)
                    
                    // Also send legacy events for backward compatibility
                    if (device.address == targetDevice?.address) {
                        when (state) {
                            BluetoothProfile.STATE_CONNECTED -> methodChannel?.invokeMethod("a2dpConnected", device.address)
                            BluetoothProfile.STATE_DISCONNECTED -> methodChannel?.invokeMethod("a2dpDisconnected", device.address)
                        }
                    }
                }
            }
        }
    }
    
    // Helper function to send A2DP state events to Flutter
    private fun sendA2dpEvent(state: String, address: String?) {
        val payload = mapOf(
            "state" to state,
            "address" to (address ?: "")
        )
        methodChannel?.invokeMethod("onA2dpStateChanged", payload)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        kioskControlChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, KIOSK_CHANNEL)

        // Register receivers
        registerReceiver(a2dpReceiver, IntentFilter(BluetoothA2dp.ACTION_CONNECTION_STATE_CHANGED))
        registerReceiver(scanReceiver, IntentFilter(BluetoothDevice.ACTION_FOUND))

        methodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "getConnectedA2dpDevices" -> {
                    result.success(getCurrentlyConnectedA2dpDevices())
                }
                "connectA2dp" -> {
                    val address = call.argument<String>("address")
                    if (address != null) result.success(connectA2dp(address))
                    else result.error("NO_ADDRESS", "No address provided", null)
                }
                "disconnectA2dp" -> result.success(disconnectA2dp())
                "getBluetoothDevices" -> {
                    // return paired immediately and begin discovery; final list will be sent via devicesUpdated
                    result.success(getBluetoothDevices())
                }
                "pairDevice" -> {
                    val address = call.argument<String>("address")
                    if (address != null) result.success(pairDevice(address))
                    else result.error("NO_ADDRESS", "No address provided", null)
                }
                "unpairDevice" -> {
                    val address = call.argument<String>("address")
                    if (address != null) result.success(unpairDevice(address))
                    else result.error("NO_ADDRESS", "No address provided", null)
                }
                else -> result.notImplemented()
            }
        }

        kioskControlChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "setHardwareButtonsBlocked" -> {
                    blockHardwareButtons = call.argument<Boolean>("blocked") ?: false
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun getCurrentlyConnectedA2dpDevices(): List<Map<String, String>> {
        val connectedDevices = mutableListOf<Map<String, String>>()
        adapter?.getProfileProxy(this, object : BluetoothProfile.ServiceListener {
            override fun onServiceConnected(profile: Int, proxy: BluetoothProfile?) {
                if (profile == BluetoothProfile.A2DP) {
                    bluetoothA2dp = proxy as BluetoothA2dp
                    try {
                        val devices = bluetoothA2dp?.connectedDevices ?: emptyList()
                        for (device in devices) {
                            connectedDevices.add(
                                mapOf(
                                    "name" to (device.name ?: "Unknown"),
                                    "address" to device.address
                                )
                            )
                        }
                        // Push immediately to Flutter
                        val payload: HashMap<String, Any> = HashMap()
                        payload["paired"] = getPairedList()
                        payload["unpaired"] = ArrayList(unpairedDevices)
                        payload["connected"] = connectedDevices
                        methodChannel?.invokeMethod("devicesUpdated", payload)
                    } catch (e: Exception) { e.printStackTrace() }
                }
            }

            override fun onServiceDisconnected(profile: Int) {
                if (profile == BluetoothProfile.A2DP) bluetoothA2dp = null
            }
        }, BluetoothProfile.A2DP)

        return connectedDevices
    }


    // Helper: get paired list as objects (used to send incremental updates)
    private fun getPairedList(): List<Map<String, String>> {
        return adapter?.bondedDevices?.map { device ->
            mapOf("name" to (device.name ?: "Unknown"), "address" to device.address)
        } ?: emptyList()
    }

    // Helper: get connected devices list
    // This method retrieves connected A2DP devices, getting the profile proxy if needed
    private fun getConnectedDevices(): List<Map<String, String>> {
        val connectedDevices = mutableListOf<Map<String, String>>()
        
        // If we already have the A2DP proxy, use it directly
        bluetoothA2dp?.let { a2dp ->
            try {
                val connectedDevicesList = a2dp.connectedDevices
                connectedDevices.addAll(
                    connectedDevicesList.map { device ->
                        mapOf(
                            "name" to (device.name ?: "Unknown"),
                            "address" to device.address
                        )
                    }
                )
            } catch (e: Exception) {
                // Handle any security exceptions or other errors
                e.printStackTrace()
            }
        } ?: run {
            // If A2DP proxy is not available, get it to detect already-connected devices
            // This is needed to detect already-connected devices on app startup
            val latch = CountDownLatch(1)
            adapter?.getProfileProxy(this, object : BluetoothProfile.ServiceListener {
                override fun onServiceConnected(profile: Int, proxy: BluetoothProfile?) {
                    if (profile == BluetoothProfile.A2DP) {
                        val a2dpProxy = proxy as? BluetoothA2dp
                        bluetoothA2dp = a2dpProxy
                        try {
                            val connectedDevicesList = a2dpProxy?.connectedDevices ?: emptyList()
                            for (device in connectedDevicesList) {
                                connectedDevices.add(
                                    mapOf(
                                        "name" to (device.name ?: "Unknown"),
                                        "address" to device.address
                                    )
                                )
                            }
                        } catch (e: Exception) {
                            e.printStackTrace()
                        }
                        latch.countDown()
                    }
                }

                override fun onServiceDisconnected(profile: Int) {
                    // Keep the proxy reference for reuse
                }
            }, BluetoothProfile.A2DP)
            
            // Wait for the profile connection (with timeout)
            try {
                latch.await(1, TimeUnit.SECONDS)
            } catch (e: InterruptedException) {
                e.printStackTrace()
            }
        }
        
        return connectedDevices
    }

    /**
     * Starts discovery, returns the current paired devices immediately.
     * When discovery finishes (~10 seconds), "devicesUpdated" method will be invoked with final lists.
     */
    private fun getBluetoothDevices(): Map<String, Any> {
        // paired devices immediate
        val pairedDevices = getPairedList()
        val connectedDevices = getConnectedDevices()

        // prepare unpaired list and start discovery
        unpairedDevices.clear()
        adapter?.let { btAdapter ->
            if (btAdapter.isDiscovering) btAdapter.cancelDiscovery()
            btAdapter.startDiscovery()
        }

        // schedule stop discovery & push final result after 10s
        handler.postDelayed({
            adapter?.cancelDiscovery()
            // Filter out any paired devices from unpaired list before sending final result
            val pairedAddresses = getPairedList().map { it["address"] }.toSet()
            val filteredUnpaired = unpairedDevices.filter { !pairedAddresses.contains(it["address"]) }
            
            val payload: HashMap<String, Any> = HashMap()
            payload["paired"] = getPairedList() // Get fresh paired devices
            payload["unpaired"] = ArrayList(filteredUnpaired)
            payload["connected"] = getConnectedDevices() // Include connected devices
            methodChannel?.invokeMethod("devicesUpdated", payload)
            methodChannel?.invokeMethod("bluetoothScanFinished", null)
        }, 10_000)

        val response: HashMap<String, Any> = HashMap()
        response["paired"] = pairedDevices
        response["unpaired"] = ArrayList(unpairedDevices) // likely empty immediately
        response["connected"] = connectedDevices // Include connected devices in immediate response
        return response
    }

    /**
     * Pair device (createBond). Returns true if pairing call was initiated.
     * Pairing itself is asynchronous (BOND_BONDED broadcast will occur on success).
     */
    private fun pairDevice(address: String): Boolean {
        val device = try {
            adapter?.getRemoteDevice(address)
        } catch (e: IllegalArgumentException) {
            null
        } ?: return false

        // If already bonded, return true
        if (device.bondState == BluetoothDevice.BOND_BONDED) return true

        return device.createBond()
    }

    /**
     * Unpair device (removeBond via reflection). Returns true if removeBond method invoked successfully.
     */
    private fun unpairDevice(address: String): Boolean {
        val device = try {
            adapter?.getRemoteDevice(address)
        } catch (e: IllegalArgumentException) {
            null
        } ?: return false

        return try {
            val method = device.javaClass.getMethod("removeBond")
            val invoked = method.invoke(device) as? Boolean
            invoked ?: true
        } catch (e: Exception) {
            e.printStackTrace()
            false
        }
    }

    @RequiresApi(Build.VERSION_CODES.S)
    private fun connectA2dp(address: String): Boolean {
        val adapter = BluetoothAdapter.getDefaultAdapter() ?: return false
        val device = try {
            adapter.getRemoteDevice(address)
        } catch (e: IllegalArgumentException) {
            return false
        }
        targetDevice = device

        if (device.bondState != BluetoothDevice.BOND_BONDED) device.createBond()

        adapter.getProfileProxy(this, object : BluetoothProfile.ServiceListener {
            override fun onServiceConnected(profile: Int, proxy: BluetoothProfile?) {
                if (profile == BluetoothProfile.A2DP) {
                    bluetoothA2dp = proxy as BluetoothA2dp
                    try {
                        val method = BluetoothA2dp::class.java.getMethod("connect", BluetoothDevice::class.java)
                        method.invoke(bluetoothA2dp, device)
                    } catch (e: Exception) { e.printStackTrace() }
                }
            }

            override fun onServiceDisconnected(profile: Int) {
                if (profile == BluetoothProfile.A2DP) bluetoothA2dp = null
            }
        }, BluetoothProfile.A2DP)

        return true
    }

    private fun disconnectA2dp(): Boolean {
        // Try to disconnect targetDevice first if set
        targetDevice?.let { device ->
            bluetoothA2dp?.let { a2dp ->
                try {
                    // Check if this device is actually connected
                    if (a2dp.getConnectionState(device) == BluetoothProfile.STATE_CONNECTED) {
                        val method = BluetoothA2dp::class.java.getMethod("disconnect", BluetoothDevice::class.java)
                        method.invoke(a2dp, device)
                        return true
                    }
                } catch (e: Exception) { e.printStackTrace() }
            }
        }
        
        // If targetDevice is not set or not connected, disconnect any connected device
        bluetoothA2dp?.let { a2dp ->
            try {
                val connectedDevicesList = a2dp.connectedDevices
                if (connectedDevicesList.isNotEmpty()) {
                    // Disconnect the first connected device
                    val deviceToDisconnect = connectedDevicesList[0]
                    val method = BluetoothA2dp::class.java.getMethod("disconnect", BluetoothDevice::class.java)
                    method.invoke(a2dp, deviceToDisconnect)
                    // Update targetDevice to null since we disconnected
                    targetDevice = null
                    return true
                }
            } catch (e: Exception) { 
                e.printStackTrace() 
            }
        }
        return false
    }

    override fun onDestroy() {
        super.onDestroy()
        try { unregisterReceiver(a2dpReceiver) } catch (e: Exception) {}
        try { unregisterReceiver(scanReceiver) } catch (e: Exception) {}
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (blockHardwareButtons && event.action == KeyEvent.ACTION_DOWN) {
            when (event.keyCode) {
                KeyEvent.KEYCODE_VOLUME_UP,
                KeyEvent.KEYCODE_VOLUME_DOWN,
                KeyEvent.KEYCODE_VOLUME_MUTE -> {
                    return true
                }
            }
        }
        return super.dispatchKeyEvent(event)
    }
}
