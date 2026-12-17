// Launches each app fresh and measures it: launch to ready, memory, idle CPU and binary size. Runs alternate
// between the apps so background load on the Mac hits each one alike.
// Usage: bench <runs> <idle seconds> <executable>...
// An app that does not know -readyFile reports launch_to_ready_ms=-1; only WindowPlacer writes that file.
import Darwin
import Foundation

let runs = Int(CommandLine.arguments[1]) ?? 5
let idle = Double(CommandLine.arguments[2]) ?? 20
let apps = Array(CommandLine.arguments.dropFirst(3))
let readyPath = NSTemporaryDirectory() + "windowplacer-bench-ready"
// Keeps a bench run out of Login Items, turns drag snapping on so its idle cost counts, and names the ready file.
let quiet = ["-loginItemConfigured", "YES", "-dragSnap", "YES", "-readyFile", readyPath]

func now() -> Double { Double(clock_gettime_nsec_np(CLOCK_UPTIME_RAW)) / 1e6 }

func usage(_ pid: pid_t) -> rusage_info_v4 {
  var info = rusage_info_v4()
  withUnsafeMutablePointer(to: &info) {
    $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { _ = proc_pid_rusage(pid, RUSAGE_INFO_V4, $0) }
  }
  return info
}

func cpuMs(_ u: rusage_info_v4) -> Double {
  var tb = mach_timebase_info()
  mach_timebase_info(&tb)
  return Double(u.ri_user_time + u.ri_system_time) * Double(tb.numer) / Double(tb.denom) / 1e6
}

func launch(_ exe: String) -> Process {
  let p = Process()
  p.executableURL = URL(fileURLWithPath: exe)
  p.arguments = quiet
  p.standardError = FileHandle.nullDevice
  try? p.run()
  return p
}

func stop(_ p: Process) { p.terminate(); p.waitUntilExit() }

struct Samples { var launchMs: [Double] = [], footprint: [Double] = [], resident: [Double] = [], idleCpu: [Double] = [] }
var samples = Array(repeating: Samples(), count: apps.count)

for _ in 0..<runs {
  for (i, exe) in apps.enumerated() {
    try? FileManager.default.removeItem(atPath: readyPath)
    let t0 = now()
    let p = launch(exe)
    while !FileManager.default.fileExists(atPath: readyPath) && now() - t0 < 3000 { usleep(500) }
    if FileManager.default.fileExists(atPath: readyPath) { samples[i].launchMs.append(now() - t0) }
    sleep(3)
    let a = usage(p.processIdentifier)
    usleep(useconds_t(idle * 1e6))
    let b = usage(p.processIdentifier)
    samples[i].footprint.append(Double(b.ri_phys_footprint) / 1_048_576)
    samples[i].resident.append(Double(b.ri_resident_size) / 1_048_576)
    samples[i].idleCpu.append(cpuMs(b) - cpuMs(a))
    stop(p)
    usleep(300_000)
  }
}

func median(_ xs: [Double]) -> Double { xs.isEmpty ? -1 : xs.sorted()[xs.count / 2] }
func all(_ xs: [Double]) -> String { xs.map { String(format: "%.0f", $0) }.joined(separator: " ") }

for (i, exe) in apps.enumerated() {
  let s = samples[i]
  let size = ((try? FileManager.default.attributesOfItem(atPath: exe)[.size]) as? Int ?? 0) / 1024
  print(URL(fileURLWithPath: exe).lastPathComponent)
  print(String(format: "  launch_to_ready_ms=%.1f footprint_mb=%.1f resident_mb=%.1f idle_cpu_ms_per_%.0fs=%.1f binary_kb=%d runs=%d",
    median(s.launchMs), median(s.footprint), median(s.resident), idle, median(s.idleCpu), size, runs))
  print("  all runs: launch_ms [\(all(s.launchMs))] idle_cpu_ms [\(all(s.idleCpu))]")
}
