"""Run the exported game in a temporary Windows AppContainer with no capabilities."""

import argparse
import ctypes as C
from ctypes import wintypes as W
import os
from pathlib import Path
import shutil
import subprocess
import uuid


class StartupInfo(C.Structure):
    _fields_ = [
        ("cb", W.DWORD), ("reserved", W.LPWSTR), ("desktop", W.LPWSTR),
        ("title", W.LPWSTR), ("x", W.DWORD), ("y", W.DWORD),
        ("width", W.DWORD), ("height", W.DWORD), ("columns", W.DWORD),
        ("rows", W.DWORD), ("fill", W.DWORD), ("flags", W.DWORD),
        ("show", W.WORD), ("reserved_bytes", W.WORD), ("reserved_data", C.c_void_p),
        ("stdin", W.HANDLE), ("stdout", W.HANDLE), ("stderr", W.HANDLE),
    ]


class StartupInfoEx(C.Structure):
    _fields_ = [("startup", StartupInfo), ("attributes", C.c_void_p)]


class ProcessInfo(C.Structure):
    _fields_ = [
        ("process", W.HANDLE), ("thread", W.HANDLE),
        ("pid", W.DWORD), ("tid", W.DWORD),
    ]


class Capabilities(C.Structure):
    _fields_ = [
        ("sid", C.c_void_p), ("entries", C.c_void_p),
        ("count", W.DWORD), ("reserved", W.DWORD),
    ]


def api(dll, name, result, *args):
    function = getattr(dll, name)
    function.restype = result
    function.argtypes = args
    return function


def check(success):
    if not success:
        raise C.WinError(C.get_last_error())


def check_hresult(result):
    if result < 0:
        raise OSError(f"AppContainer API returned 0x{result & 0xffffffff:08X}")


def verify_binary(binary: Path, output: Path):
    kernel = C.WinDLL("kernel32", use_last_error=True)
    security = C.WinDLL("advapi32", use_last_error=True)
    userenv = C.WinDLL("userenv")
    ole = C.WinDLL("ole32")
    pointer = C.c_void_p
    pointer_ref = C.POINTER(pointer)
    create_profile = api(userenv, "CreateAppContainerProfile", C.c_long, W.LPCWSTR,
                         W.LPCWSTR, W.LPCWSTR, pointer, W.DWORD, pointer_ref)
    delete_profile = api(userenv, "DeleteAppContainerProfile", C.c_long, W.LPCWSTR)
    get_folder = api(userenv, "GetAppContainerFolderPath", C.c_long, W.LPCWSTR, pointer_ref)
    sid_to_text = api(security, "ConvertSidToStringSidW", W.BOOL, pointer, pointer_ref)
    free_sid = api(security, "FreeSid", pointer, pointer)
    local_free = api(kernel, "LocalFree", pointer, pointer)
    task_free = api(ole, "CoTaskMemFree", None, pointer)
    init_attributes = api(kernel, "InitializeProcThreadAttributeList", W.BOOL,
                           pointer, W.DWORD, W.DWORD, C.POINTER(C.c_size_t))
    delete_attributes = api(kernel, "DeleteProcThreadAttributeList", None, pointer)
    update_attributes = api(kernel, "UpdateProcThreadAttribute", W.BOOL, pointer,
                            W.DWORD, C.c_size_t, pointer, C.c_size_t, pointer, pointer)
    create_process = api(kernel, "CreateProcessW", W.BOOL, W.LPCWSTR, W.LPWSTR,
                         pointer, pointer, W.BOOL, W.DWORD, pointer, W.LPCWSTR,
                         C.POINTER(StartupInfoEx), C.POINTER(ProcessInfo))
    open_token = api(security, "OpenProcessToken", W.BOOL, W.HANDLE, W.DWORD, pointer_ref)
    token_info = api(security, "GetTokenInformation", W.BOOL, W.HANDLE, C.c_int,
                     pointer, W.DWORD, C.POINTER(W.DWORD))
    resume = api(kernel, "ResumeThread", W.DWORD, W.HANDLE)
    wait = api(kernel, "WaitForSingleObject", W.DWORD, W.HANDLE, W.DWORD)
    exit_code = api(kernel, "GetExitCodeProcess", W.BOOL, W.HANDLE, C.POINTER(W.DWORD))
    terminate = api(kernel, "TerminateProcess", W.BOOL, W.HANDLE, W.UINT)
    close = api(kernel, "CloseHandle", W.BOOL, W.HANDLE)

    name = f"RetroRedline.Offline.{uuid.uuid4().hex}"
    sid, sid_text, folder, token = pointer(), pointer(), pointer(), pointer()
    process = ProcessInfo()
    attributes = None
    initialized = False
    check_hresult(create_profile(name, name, "Temporary offline QA", None, 0, C.byref(sid)))
    try:
        check(sid_to_text(sid, C.byref(sid_text)))
        check_hresult(get_folder(C.wstring_at(sid_text), C.byref(folder)))
        workspace = Path(C.wstring_at(folder)) / "RetroRedlineQA"
        workspace.mkdir()
        exe = workspace / binary.name
        shutil.copyfile(binary, exe)
        log = workspace / "offline.log"

        required = C.c_size_t()
        init_attributes(None, 1, 0, C.byref(required))
        attributes = C.create_string_buffer(required.value)
        check(init_attributes(attributes, 1, 0, C.byref(required)))
        initialized = True
        capabilities = Capabilities(sid, None, 0, 0)
        check(update_attributes(attributes, 0, 0x00020009, C.byref(capabilities),
                                C.sizeof(capabilities), None, None))
        startup = StartupInfoEx()
        startup.startup.cb = C.sizeof(startup)
        startup.attributes = C.cast(attributes, pointer)
        arguments = C.create_unicode_buffer(subprocess.list2cmdline([
            str(exe), "--headless", "--quit-after", "3600", "--log-file",
            str(log), "--", "--verify-content",
        ]))
        env = dict(os.environ, APPDATA=str(workspace))
        block = C.create_unicode_buffer("\0".join(
            f"{key}={env[key]}" for key in sorted(env, key=str.casefold)
        ) + "\0\0")
        # Extended startup attributes, Unicode environment, and a suspended main thread.
        check(create_process(str(exe), arguments, None, None, False, 0x00080404,
                             block, str(workspace), C.byref(startup), C.byref(process)))

        check(open_token(process.process, 0x0008, C.byref(token)))
        is_container, returned = W.DWORD(), W.DWORD()
        check(token_info(token, 29, C.byref(is_container), C.sizeof(is_container), C.byref(returned)))
        token_info(token, 30, None, 0, C.byref(returned))
        groups = C.create_string_buffer(returned.value)
        check(token_info(token, 30, groups, C.sizeof(groups), C.byref(returned)))
        count = C.cast(groups, C.POINTER(W.DWORD)).contents.value
        if not is_container.value or count:
            raise RuntimeError(f"Expected AppContainer with zero capabilities, got {is_container.value}/{count}")
        print(f"Windows AppContainer token: yes, capabilities: {count}", flush=True)
        check(resume(process.thread) != 0xffffffff)
        if wait(process.process, 90000) != 0:
            raise TimeoutError("Offline game check did not exit within 90 seconds")
        code = W.DWORD()
        check(exit_code(process.process, C.byref(code)))
        if log.exists():
            shutil.copyfile(log, output)
        text = output.read_text(encoding="utf-8", errors="replace") if log.exists() else ""
        print(text, end="")
        if (code.value or "SCRIPT ERROR" in text or "ERROR:" in text
                or "Retro Redline content check: stock=true, custom=true" not in text):
            raise RuntimeError(f"Offline content check failed (process exit {code.value})")
    finally:
        if process.process:
            if wait(process.process, 0) != 0:
                terminate(process.process, 1)
                wait(process.process, 5000)
            close(process.thread)
            close(process.process)
        if token:
            close(token)
        if initialized:
            delete_attributes(attributes)
        if folder:
            task_free(folder)
        if sid_text:
            local_free(sid_text)
        free_sid(sid)
        check_hresult(delete_profile(name))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--exe", type=Path, default=Path("build/RetroRedline.exe"))
    parser.add_argument("--log", type=Path, default=Path("build/windows-offline.log"))
    args = parser.parse_args()
    verify_binary(args.exe.resolve(strict=True), args.log.resolve())


if __name__ == "__main__":
    main()
