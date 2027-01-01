# room.py <program> <kilobytes>: sets how much room the program's main thread gets. room.py <report.ips>: says where it crashed.
import json, struct, sys

path = sys.argv[1]
if path.endswith(".ips"):
    report = json.loads(open(path).read().split("\n", 1)[1])
    print("CRASH", report.get("exception"), report.get("termination"), report.get("asi"))
    images = report["usedImages"]
    for thread in report["threads"]:
        if thread.get("triggered"):
            frames = thread["frames"]
            print(len(frames), "calls deep on", thread.get("queue") or thread.get("name"))
            for frame in frames[:25]:
                print("   ", images[frame["imageIndex"]].get("name"), frame.get("symbol") or hex(frame["imageOffset"]))
    sys.exit()
data = bytearray(open(path, "rb").read())
magic, _, _, _, count, _, _, _ = struct.unpack_from("<8I", data)
assert magic == 0xfeedfacf, "only for programs of one kind of processor"
at, found = 32, False
for _ in range(count):
    command, size = struct.unpack_from("<2I", data, at)
    if command == 0x80000028:
        struct.pack_into("<Q", data, at + 16, int(sys.argv[2]) * 1024)
        found = True
    at += size
assert found, "it does not say where it begins"
open(path, "wb").write(data)
print("room for the main thread:", sys.argv[2], "KB")
