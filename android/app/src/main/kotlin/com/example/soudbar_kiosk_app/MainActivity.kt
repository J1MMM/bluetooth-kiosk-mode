package com.example.soudbar_kiosk_app


import android.Manifest
import android.bluetooth.*
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.annotation.RequiresApi
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

@RequiresApi(Build.VERSION_CODES.S)
class MainActivity : FlutterActivity() {

    private val CHANNEL = "com.example.soundbar_kiosk/bluetooth_a2dp"
    private var bluetoothA2dp: BluetoothA2dp? = null
    private var targetDevice: BluetoothDevice? = null
    private var methodChannel: MethodChannel? = null
    private val adapter: BluetoothAdapter? = BluetoothAdapter.getDefaultAdapter()

    private val unpairedDevices = mutableListOf<Map<String, String>>()
    private val handler = Handler(Looper.getMainLooper())

    // Permission request codes
    private val BLUETOOTH_PERMISSION_REQUEST_CODE = 1001
    
    // Required permissions for Android 12+
    private val requiredPermissions = arrayOf(
        Manifest.permission.BLUETOOTH_CONNECT,
        Manifest.permission.BLUETOOTH_SCAN,
        Manifest.permission.ACCESS_FINE_LOCATION
    )

    // Scan receiver: collects discovered (unpaired) devices
    private val scanReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            when (intent?.action) {
                BluetoothDevice.ACTION_FOUND -> {
                    val device = intent.getParcelableExtra<BluetoothDevice>(BluetoothDevice.EXTRA_DEVICE)
                    if (device != null) {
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
                if (device != null && device.address == targetDevice?.address) {
                    when (state) {
                        BluetoothProfile.STATE_CONNECTED -> methodChannel?.invokeMethod("a2dpConnected", device.address)
                        BluetoothProfile.STATE_DISCONNECTED -> methodChannel?.invokeMethod("a2dpDisconnected", device.address)
                    }
                }
            }
        }
    }

    // Bluetooth state receiver: monitors when Bluetooth is turned on/off
    private val bluetoothStateReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            when (intent?.action) {
                BluetoothAdapter.ACTION_STATE_CHANGED -> {
                    val state = intent.getIntExtra(BluetoothAdapter.EXTRA_STATE, BluetoothAdapter.ERROR)
                    when (state) {
                        BluetoothAdapter.STATE_OFF -> {
                            methodChannel?.invokeMethod("bluetoothStateChanged", mapOf("state" to "off"))
                        }
                        BluetoothAdapter.STATE_ON -> {
                            methodChannel?.invokeMethod("bluetoothStateChanged", mapOf("state" to "on"))
                        }
                        BluetoothAdapter.STATE_TURNING_ON -> {
                            methodChannel?.invokeMethod("bluetoothStateChanged", mapOf("state" to "turning_on"))
                        }
                        BluetoothAdapter.STATE_TURNING_OFF -> {
                            methodChannel?.invokeMethod("bluetoothStateChanged", mapOf("state" to "turning_off"))
                        }
                    }
                }
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)

        // Register receivers
        registerReceiver(a2dpReceiver, IntentFilter(BluetoothA2dp.ACTION_CONNECTION_STATE_CHANGED))
        registerReceiver(scanReceiver, IntentFilter(BluetoothDevice.ACTION_FOUND))
        registerReceiver(bluetoothStateReceiver, IntentFilter(BluetoothAdapter.ACTION_STATE_CHANGED))

        methodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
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
                "isBluetoothEnabled" -> {
                    result.success(adapter?.isEnabled ?: false)
                }
                "enableBluetooth" -> {
                    result.success(enableBluetooth())
                }
                "disableBluetooth" -> {
                    result.success(disableBluetooth())
                }
                "requestBluetoothPermissions" -> {
                    result.success(requestBluetoothPermissions())
                }
                "checkBluetoothPermissions" -> {
                    result.success(hasBluetoothPermissions())
                }
                else -> result.notImplemented()
            }
        }
    }

    // Helper: get paired list as objects (used to send incremental updates)
    private fun getPairedList(): List<Map<String, String>> {
        return try {
            // Check permissions first
            if (!hasBluetoothPermissions()) {
                return emptyList()
            }
            
            adapter?.bondedDevices?.map { device ->
                mapOf("name" to (device.name ?: "Unknown"), "address" to device.address)
            } ?: emptyList()
        } catch (e: SecurityException) {
            // Handle missing BLUETOOTH_CONNECT permission
            methodChannel?.invokeMethod("bluetoothPermissionError", "Missing BLUETOOTH_CONNECT permission")
            emptyList()
        }
    }

    /**
     * Starts discovery, returns the current paired devices immediately.
     * When discovery finishes (~10 seconds), "devicesUpdated" method will be invoked with final lists.
     */
    private fun getBluetoothDevices(): Map<String, Any> {
        // Check permissions first
        if (!hasBluetoothPermissions()) {
            methodChannel?.invokeMethod("bluetoothPermissionError", "Bluetooth permissions required")
            return mapOf(
                "paired" to emptyList<Map<String, String>>(),
                "unpaired" to emptyList<Map<String, String>>()
            )
        }

        // paired devices immediate
        val pairedDevices = getPairedList()

        // prepare unpaired list and start discovery
        unpairedDevices.clear()
        adapter?.let { btAdapter ->
            try {
                if (btAdapter.isDiscovering) btAdapter.cancelDiscovery()
                btAdapter.startDiscovery()
            } catch (e: SecurityException) {
                // Handle missing BLUETOOTH_SCAN permission
                methodChannel?.invokeMethod("bluetoothPermissionError", "Missing BLUETOOTH_SCAN permission")
            }
        }

        // schedule stop discovery & push final result after 10s
        handler.postDelayed({
            try {
                adapter?.cancelDiscovery()
            } catch (e: SecurityException) {
                // Handle permission error silently for cleanup
            }
            val payload: HashMap<String, Any> = HashMap()
            payload["paired"] = getPairedList() // Get fresh paired devices
            payload["unpaired"] = ArrayList(unpairedDevices)
            methodChannel?.invokeMethod("devicesUpdated", payload)
            methodChannel?.invokeMethod("bluetoothScanFinished", null)
        }, 10_000)

        val response: HashMap<String, Any> = HashMap()
        response["paired"] = pairedDevices
        response["unpaired"] = ArrayList(unpairedDevices) // likely empty immediately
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
        targetDevice?.let { device ->
            bluetoothA2dp?.let { a2dp ->
                try {
                    val method = BluetoothA2dp::class.java.getMethod("disconnect", BluetoothDevice::class.java)
                    method.invoke(a2dp, device)
                    return true
                } catch (e: Exception) { e.printStackTrace() }
            }
        }
        return false
    }

    /**
     * Enable Bluetooth programmatically (for kiosk mode)
     */
    private fun enableBluetooth(): Boolean {
        return try {
            adapter?.enable() ?: false
        } catch (e: Exception) {
            e.printStackTrace()
            false
        }
    }

    /**
     * Disable Bluetooth programmatically (for kiosk mode)
     */
    private fun disableBluetooth(): Boolean {
        return try {
            adapter?.disable() ?: false
        } catch (e: Exception) {
            e.printStackTrace()
            false
        }
    }

    /**
     * Check if all required Bluetooth permissions are granted
     */
    private fun hasBluetoothPermissions(): Boolean {
        return requiredPermissions.all { permission ->
            ContextCompat.checkSelfPermission(this, permission) == PackageManager.PERMISSION_GRANTED
        }
    }

    /**
     * Request Bluetooth permissions
     */
    private fun requestBluetoothPermissions(): Boolean {
        val missingPermissions = requiredPermissions.filter { permission ->
            ContextCompat.checkSelfPermission(this, permission) != PackageManager.PERMISSION_GRANTED
        }

        return if (missingPermissions.isNotEmpty()) {
            ActivityCompat.requestPermissions(
                this,
                missingPermissions.toTypedArray(),
                BLUETOOTH_PERMISSION_REQUEST_CODE
            )
            false // Will be handled in onRequestPermissionsResult
        } else {
            true // All permissions already granted
        }
    }

    /**
     * Handle permission request results
     */
    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        
        if (requestCode == BLUETOOTH_PERMISSION_REQUEST_CODE) {
            val allGranted = grantResults.all { it == PackageManager.PERMISSION_GRANTED }
            
            if (allGranted) {
                methodChannel?.invokeMethod("bluetoothPermissionGranted", true)
            } else {
                methodChannel?.invokeMethod("bluetoothPermissionDenied", "Bluetooth permissions are required for device connection")
            }
        }
    }

    override fun onDestroy() {
        super.onDestroy()
        try { unregisterReceiver(a2dpReceiver) } catch (e: Exception) {}
        try { unregisterReceiver(scanReceiver) } catch (e: Exception) {}
        try { unregisterReceiver(bluetoothStateReceiver) } catch (e: Exception) {}
    }
}
