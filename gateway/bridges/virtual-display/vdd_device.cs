// vdd_device.cs - Billet MCP Suite virtual display installer helper.
// Tiny devcon equivalent for ONE job: create / remove the Root\MttVDD
// device node for the VirtualDrivers Virtual Display Driver.
// WHY THIS EXISTS: pnputil /add-driver only puts a driver package in
// the driver store - it does NOT create a device. The Virtual Display
// Driver is a root-enumerated Indirect Display Driver, so a device
// node (hardware ID Root\MttVDD) has to be created, then the driver
// bound to it. That is what devcon / nefcon do; devcon is NOT shipped
// with Windows, so this helper does the same calls through SetupAPI
// and is compiled on the tower with the in-box .NET Framework
// compiler (csc.exe) - no SDK, no download, no extra tool.
//   install <inf-path>   - create Root\MttVDD + bind the driver
//   remove               - remove the Root\MttVDD device node
// Exit 0 = done, 1 = usage error, 2 = SetupAPI call failed (the
// Windows error code is printed), 3 = driver bind failed.
// NOT TESTED on Windows yet (written from the documented SetupAPI /
// devcon flow). If it fails, the installer script says so plainly
// and falls back to the Device Manager manual steps - it never
// pretends the display is there. ASCII only.
using System;
using System.Runtime.InteropServices;
using System.Text;

class VddDevice
{
    static readonly Guid GUID_DEVCLASS_DISPLAY = new Guid("4d36e968-e325-11ce-bfc1-08002be10318");
    const uint DIGCF_PRESENT = 0x00000002;
    const uint DICD_GENERATE_ID = 0x00000001;
    const uint SPDRP_HARDWAREID = 0x00000001;
    const uint DIF_REGISTERDEVICE = 0x00000019;
    const uint DIF_REMOVE = 0x00000005;
    const uint INSTALLFLAG_FORCE = 0x00000001;
    const int ERROR_NO_MORE_ITEMS = 259;

    [StructLayout(LayoutKind.Sequential)]
    struct SP_DEVINFO_DATA
    {
        public uint cbSize;
        public Guid ClassGuid;
        public uint DevInst;
        public IntPtr Reserved;
    }

    [DllImport("setupapi.dll", SetLastError = true)]
    static extern IntPtr SetupDiCreateDeviceInfoList(ref Guid classGuid, IntPtr hwndParent);

    [DllImport("setupapi.dll", SetLastError = true)]
    static extern bool SetupDiDestroyDeviceInfoList(IntPtr deviceInfoSet);

    [DllImport("setupapi.dll", SetLastError = true, CharSet = CharSet.Auto)]
    static extern bool SetupDiCreateDeviceInfo(IntPtr deviceInfoSet, string deviceName,
        ref Guid classGuid, string deviceDescription, IntPtr hwndParent,
        uint creationFlags, out SP_DEVINFO_DATA deviceInfoData);

    [DllImport("setupapi.dll", SetLastError = true)]
    static extern bool SetupDiSetDeviceRegistryProperty(IntPtr deviceInfoSet,
        ref SP_DEVINFO_DATA deviceInfoData, uint property, string[] propertyBuffer, uint propertyBufferSize);

    [DllImport("setupapi.dll", SetLastError = true)]
    static extern bool SetupDiCallClassInstaller(uint installFunction,
        IntPtr deviceInfoSet, ref SP_DEVINFO_DATA deviceInfoData);

    [DllImport("newdev.dll", SetLastError = true, CharSet = CharSet.Auto)]
    static extern bool UpdateDriverForPlugAndPlayDevices(IntPtr hwndParent,
        string hardwareId, string fullInfPath, uint installFlags, out bool rebootRequired);

    [DllImport("setupapi.dll", SetLastError = true)]
    static extern IntPtr SetupDiGetClassDevs(ref Guid classGuid, string enumerator,
        IntPtr hwndParent, uint flags);

    [DllImport("setupapi.dll", SetLastError = true)]
    static extern bool SetupDiEnumDeviceInfo(IntPtr deviceInfoSet, uint memberIndex,
        ref SP_DEVINFO_DATA deviceInfoData);

    [DllImport("setupapi.dll", SetLastError = true, CharSet = CharSet.Auto)]
    static extern bool SetupDiGetDeviceRegistryProperty(IntPtr deviceInfoSet,
        ref SP_DEVINFO_DATA deviceInfoData, uint property, out uint propertyRegDataType,
        byte[] propertyBuffer, uint propertyBufferSize, out uint requiredSize);

    static int Main(string[] args)
    {
        if (args.Length < 1 || (args[0] != "install" && args[0] != "remove"))
        {
            Console.WriteLine("usage: vdd_device.exe install <MttVDD.inf path>");
            Console.WriteLine("       vdd_device.exe remove");
            return 1;
        }
        if (args[0] == "install") return Install(args.Length > 1 ? args[1] : "");
        return Remove();
    }

    static int Install(string infPath)
    {
        if (infPath == "" || !System.IO.File.Exists(infPath))
        {
            Console.WriteLine("vdd_device: INF not found: " + infPath);
            return 1;
        }
        IntPtr list = SetupDiCreateDeviceInfoList(ref GUID_DEVCLASS_DISPLAY, IntPtr.Zero);
        if (list == new IntPtr(-1))
        {
            Console.WriteLine("vdd_device: SetupDiCreateDeviceInfoList failed, error " + Marshal.GetLastWin32Error());
            return 2;
        }
        try
        {
            SP_DEVINFO_DATA dev = new SP_DEVINFO_DATA();
            dev.cbSize = (uint)Marshal.SizeOf(typeof(SP_DEVINFO_DATA));
            Guid g = GUID_DEVCLASS_DISPLAY;
            if (!SetupDiCreateDeviceInfo(list, "Root\\MttVDD", ref g, null, IntPtr.Zero, DICD_GENERATE_ID, out dev))
            {
                Console.WriteLine("vdd_device: SetupDiCreateDeviceInfo failed, error " + Marshal.GetLastWin32Error());
                return 2;
            }
            string[] hwIds = new string[] { "Root\\MttVDD", null };
            // Property buffer size is bytes: two null-terminated strings.
            uint size = (uint)((hwIds[0].Length + 1 + 1) * 2);
            if (!SetupDiSetDeviceRegistryProperty(list, ref dev, SPDRP_HARDWAREID, hwIds, size))
            {
                Console.WriteLine("vdd_device: SetupDiSetDeviceRegistryProperty failed, error " + Marshal.GetLastWin32Error());
                return 2;
            }
            if (!SetupDiCallClassInstaller(DIF_REGISTERDEVICE, list, ref dev))
            {
                Console.WriteLine("vdd_device: DIF_REGISTERDEVICE failed, error " + Marshal.GetLastWin32Error());
                return 2;
            }
            bool reboot;
            if (!UpdateDriverForPlugAndPlayDevices(IntPtr.Zero, "Root\\MttVDD", infPath, INSTALLFLAG_FORCE, out reboot))
            {
                Console.WriteLine("vdd_device: UpdateDriverForPlugAndPlayDevices failed, error " + Marshal.GetLastWin32Error());
                return 3;
            }
            Console.WriteLine("vdd_device: Root\\MttVDD created and driver bound (reboot needed: " + reboot + ").");
            return 0;
        }
        finally { SetupDiDestroyDeviceInfoList(list); }
    }

    static int Remove()
    {
        Guid g = GUID_DEVCLASS_DISPLAY;
        IntPtr list = SetupDiGetClassDevs(ref g, "Root", IntPtr.Zero, DIGCF_PRESENT);
        if (list == new IntPtr(-1))
        {
            Console.WriteLine("vdd_device: SetupDiGetClassDevs failed, error " + Marshal.GetLastWin32Error());
            return 2;
        }
        int removed = 0;
        try
        {
            for (uint i = 0; ; i++)
            {
                SP_DEVINFO_DATA dev = new SP_DEVINFO_DATA();
                dev.cbSize = (uint)Marshal.SizeOf(typeof(SP_DEVINFO_DATA));
                if (!SetupDiEnumDeviceInfo(list, i, ref dev))
                {
                    if (Marshal.GetLastWin32Error() == ERROR_NO_MORE_ITEMS) break;
                    continue;
                }
                byte[] buf = new byte[512];
                uint type, needed;
                if (!SetupDiGetDeviceRegistryProperty(list, ref dev, SPDRP_HARDWAREID, out type, buf, (uint)buf.Length, out needed)) continue;
                string hw = Encoding.Unicode.GetString(buf, 0, (int)needed).TrimEnd('\0');
                if (hw.IndexOf("MttVDD", StringComparison.OrdinalIgnoreCase) < 0) continue;
                if (SetupDiCallClassInstaller(DIF_REMOVE, list, ref dev))
                {
                    Console.WriteLine("vdd_device: removed " + hw);
                    removed++;
                }
                else
                {
                    Console.WriteLine("vdd_device: DIF_REMOVE failed for " + hw + ", error " + Marshal.GetLastWin32Error());
                }
            }
        }
        finally { SetupDiDestroyDeviceInfoList(list); }
        Console.WriteLine("vdd_device: removed " + removed + " MttVDD device(s).");
        return 0;
    }
}
