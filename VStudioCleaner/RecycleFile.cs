using System;
using System.IO;
using System.Runtime.InteropServices;

namespace VStudioCleaner_ns
{
    /// <summary>
    /// Delete file or directory by placing it in recycle bin so it can undone.
    ///
    /// SHFILEOPSTRUCT is declared with 1-byte packing in shellapi.h on 32-bit Windows but
    /// natural packing on 64-bit Windows. Both layouts are declared here and the right one
    /// is picked at runtime, so a single AnyCPU build works in 32-bit and 64-bit processes.
    /// </summary>
    static class RecycleFile
    {
        const uint FO_DELETE = 0x0003;

        const ushort FOF_SILENT = 0x0004;
        const ushort FOF_NOCONFIRMATION = 0x0010;
        const ushort FOF_ALLOWUNDO = 0x0040;
        const ushort FOF_NOERRORUI = 0x0400;
        const ushort FOF_NORECURSEREPARSE = 0x8000;

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        struct SHFILEOPSTRUCT64
        {
            public IntPtr hwnd;
            public uint wFunc;
            public string pFrom;
            public string pTo;
            public ushort fFlags;
            public int fAnyOperationsAborted;
            public IntPtr hNameMappings;
            public string lpszProgressTitle;
        }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode, Pack = 1)]
        struct SHFILEOPSTRUCT32
        {
            public IntPtr hwnd;
            public uint wFunc;
            public string pFrom;
            public string pTo;
            public ushort fFlags;
            public int fAnyOperationsAborted;
            public IntPtr hNameMappings;
            public string lpszProgressTitle;
        }

        [DllImport("shell32.dll", CharSet = CharSet.Unicode, EntryPoint = "SHFileOperationW")]
        static extern int SHFileOperation64(ref SHFILEOPSTRUCT64 lpFileOp);

        [DllImport("shell32.dll", CharSet = CharSet.Unicode, EntryPoint = "SHFileOperationW")]
        static extern int SHFileOperation32(ref SHFILEOPSTRUCT32 lpFileOp);

        /// <summary>
        ///     Delete file or directory by moving it to the recycle bin.
        ///     THROW - IOException on failure.
        /// </summary>
        public static void DeleteFile(string path)
        {
            const ushort flags = FOF_ALLOWUNDO | FOF_NOCONFIRMATION | FOF_SILENT | FOF_NORECURSEREPARSE | FOF_NOERRORUI;
            string from = path + '\0' + '\0';   // list must be double null terminated
            int result;

            if (IntPtr.Size == 8)
            {
                var shf = new SHFILEOPSTRUCT64 { wFunc = FO_DELETE, pFrom = from, fFlags = flags };
                result = SHFileOperation64(ref shf);
                if (result == 0 && shf.fAnyOperationsAborted != 0)
                    result = -1;
            }
            else
            {
                var shf = new SHFILEOPSTRUCT32 { wFunc = FO_DELETE, pFrom = from, fFlags = flags };
                result = SHFileOperation32(ref shf);
                if (result == 0 && shf.fAnyOperationsAborted != 0)
                    result = -1;
            }

            if (result != 0)
            {
                string errMsg;
                switch (result)
                {
                    case -1:
                        errMsg = "Delete aborted";
                        break;
                    case 5:
                        errMsg = "Delete failed, access denied";
                        break;
                    case 32:
                        errMsg = "Delete failed, file is in use by another process";
                        break;
                    default:
                        errMsg = string.Format("Delete error {0}", result);
                        break;
                }

                throw new IOException(errMsg + ": " + path);
            }
        }
    }
}
