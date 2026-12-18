import Testing
import PlacerCore

let laptop = Display(frame: Box(x: 0, y: 0, width: 1440, height: 900), visible: screen)
let external = Display(frame: Box(x: 1440, y: 0, width: 2560, height: 1440), visible: Box(x: 1440, y: 0, width: 2560, height: 1440))
let loose = Box(x: 100, y: 100, width: 500, height: 400)

@Test func `pressing a half shortcut again cycles half, third, two thirds and back`() throws {
  var planner = Planner()
  var window = loose
  var widths: [Double] = []
  for _ in 0..<4 {
    window = try place(&planner, .leftHalf, pid: 7, window: window, displays: [laptop])
    widths.append(window.width)
  }
  #expect(widths == [720, 480, 960, 720])
}

@Test func `moving the window by hand ends the cycle`() throws {
  var planner = Planner()
  let first = try place(&planner, .leftHalf, pid: 7, window: loose, displays: [laptop])
  let nudged = Box(x: first.x + 30, y: first.y, width: first.width, height: first.height)
  let again = try place(&planner, .leftHalf, pid: 7, window: nudged, displays: [laptop])
  #expect(again.width == 720)
}

@Test func `another shortcut, another app, or another window ends the cycle`() throws {
  var planner = Planner()
  let half = try place(&planner, .leftHalf, pid: 7, window: loose, displays: [laptop])
  let other = try place(&planner, .rightHalf, pid: 7, window: half, displays: [laptop])
  #expect(other.width == 720)
  let left = try place(&planner, .leftHalf, pid: 7, window: loose, displays: [laptop])
  let elsewhere = try place(&planner, .leftHalf, pid: 8, window: left, displays: [laptop])
  #expect(elsewhere.width == 480)
  _ = planner.plan(.center, pid: 8, window: left, displays: [laptop])
  let afterCenter = try place(&planner, .leftHalf, pid: 8, window: left, displays: [laptop])
  #expect(afterCenter.width == 480)
}

@Test func `a window that already fills a half goes straight to the third`() throws {
  var planner = Planner()
  let full = Box(x: 0, y: 25, width: 720, height: 875)
  let next = try place(&planner, .leftHalf, pid: 3, window: full, displays: [laptop])
  #expect(next.width == 480)
}

@Test func `a window that settles a little off its target still cycles`() throws {
  var planner = Planner()
  let aimed = try place(&planner, .leftHalf, pid: 7, window: loose, displays: [laptop])
  let grid = Box(x: aimed.x, y: aimed.y, width: aimed.width - 9, height: aimed.height - 7)
  planner.settle(grid)
  let next = try place(&planner, .leftHalf, pid: 7, window: grid, displays: [laptop])
  #expect(next.width == 480)
}

@Test func `with cycling off a repeat gives the same half`() throws {
  var planner = Planner()
  planner.cycles = false
  var window = loose
  for _ in 0..<3 { window = try place(&planner, .leftHalf, pid: 7, window: window, displays: [laptop]) }
  #expect(window.width == 720)
}

@Test func `a single shape action repeats without cycling`() throws {
  var planner = Planner()
  let first = try place(&planner, .maximize, pid: 7, window: loose, displays: [laptop])
  let second = try place(&planner, .maximize, pid: 7, window: first, displays: [laptop])
  #expect(first == screen && second == screen)
}

@Test func `next display moves to the display on the right and wraps around`() throws {
  var planner = Planner()
  let onLaptop = Box(x: 720, y: 25, width: 720, height: 875)
  let moved = try place(&planner, .nextDisplay, pid: 7, window: onLaptop, displays: [external, laptop])
  #expect(moved == Box(x: 1440 + 1280, y: 0, width: 1280, height: 1440))
  let back = try place(&planner, .nextDisplay, pid: 7, window: moved, displays: [external, laptop])
  #expect(back == onLaptop)
}

@Test func `previous display moves left and wraps, undoing next display`() throws {
  var planner = Planner()
  let onLaptop = Box(x: 720, y: 25, width: 720, height: 875)
  let wrapped = try place(&planner, .previousDisplay, pid: 7, window: onLaptop, displays: [external, laptop])
  #expect(wrapped.x >= 1440)
  let third = Display(frame: Box(x: -1000, y: 0, width: 1000, height: 800), visible: Box(x: -1000, y: 0, width: 1000, height: 800))
  let next = try place(&planner, .nextDisplay, pid: 7, window: onLaptop, displays: [external, laptop, third])
  let back = try place(&planner, .previousDisplay, pid: 7, window: next, displays: [external, laptop, third])
  #expect(back == onLaptop)
  let left = try place(&planner, .previousDisplay, pid: 7, window: onLaptop, displays: [external, laptop, third])
  #expect(left.isInside(third.visible))
}

@Test func `restore gives the frame from before the first placement of a run`() {
  var restore = Restore<Int>()
  restore.placed(1, from: loose, to: screen)
  restore.placed(1, from: screen, to: Box(x: 0, y: 25, width: 720, height: 875))
  restore.placed(2, from: Box(x: 5, y: 5, width: 50, height: 50), to: screen)
  #expect(restore.take(1) == loose)
  #expect(restore.take(1) == nil)
  let moved = Box(x: 40, y: 40, width: 300, height: 300)
  restore.placed(2, from: moved, to: screen)
  #expect(restore.take(2) == moved)
}

@Test func `restore forgets the oldest window past its capacity`() {
  var restore = Restore<Int>()
  for window in 0...Restore<Int>.capacity { restore.placed(window, from: loose, to: screen) }
  #expect(restore.take(0) == nil)
  #expect(restore.take(Restore<Int>.capacity) == loose)
}

@Test func `a gap pulls every planned frame in from the screen edge`() throws {
  var planner = Planner()
  planner.gap = 8
  let half = try place(&planner, .leftHalf, pid: 7, window: loose, displays: [laptop])
  #expect(half == Box(x: 8, y: 33, width: 708, height: 859))
  let full = try place(&planner, .maximize, pid: 7, window: loose, displays: [laptop])
  #expect(full == Box(x: 8, y: 33, width: 1424, height: 859))
  let edge = try place(&planner, .moveRight, pid: 7, window: loose, displays: [laptop])
  #expect(edge.maxX == 1432)
  planner.gap = 500
  #expect(planner.gap == Planner.maxGap)
}

@Test func `with Stage Manager's strip showing a placed window leaves it clear`() throws {
  var planner = Planner()
  let staged = laptop.reserving(strip: Display.stageStrip, onRight: false)
  let full = try place(&planner, .maximize, pid: 7, window: loose, displays: [staged])
  #expect(full == Box(x: 180, y: 25, width: 1260, height: 875))
  let left = try place(&planner, .leftHalf, pid: 7, window: loose, displays: [staged])
  #expect(left.x == 180 && left.width == 630)
  let docked = laptop.reserving(strip: Display.stageStrip, onRight: true)
  #expect(try place(&planner, .rightHalf, pid: 8, window: loose, displays: [docked]).maxX == 1260)
  let narrow = Display(frame: Box(x: 0, y: 0, width: 300, height: 600), visible: Box(x: 0, y: 0, width: 300, height: 600))
  #expect(narrow.reserving(strip: Display.stageStrip, onRight: false) == narrow)
}

@Test func `restore and full screen are the placer's to answer`() {
  var planner = Planner()
  #expect(planner.plan(.restore, pid: 7, window: loose, displays: [laptop]) == nil)
  #expect(planner.plan(.fullScreen, pid: 7, window: loose, displays: [laptop]) == nil)
}

@Test func `next display does nothing with one display`() {
  var planner = Planner()
  #expect(planner.plan(.nextDisplay, pid: 7, window: loose, displays: [laptop]) == nil)
  #expect(planner.plan(.leftHalf, pid: 7, window: loose, displays: []) == nil)
}

@Test func `the display holding most of the window decides where a half goes`() throws {
  var planner = Planner()
  let straddling = Box(x: 1300, y: 100, width: 500, height: 400)
  let frame = try place(&planner, .rightHalf, pid: 7, window: straddling, displays: [laptop, external])
  #expect(frame.x == 1440 + 1280)
}

@Test func `a drag names its own display`() throws {
  var planner = Planner()
  let frame = try place(&planner, .leftHalf, pid: 7, window: loose, displays: [laptop, external], host: external)
  #expect(frame == Box(x: 1440, y: 0, width: 1280, height: 1440))
}

@Test func `edge zones follow the pointer`() throws {
  let displays = [laptop, external]
  #expect(Edges.zone(x: 0, y: 450, in: displays)?.action == .leftHalf)
  #expect(Edges.zone(x: 1439.5, y: 450, in: displays)?.action == .rightHalf)
  #expect(Edges.zone(x: 1440, y: 700, in: displays)?.action == .leftHalf)
  #expect(Edges.zone(x: 720, y: 0, in: displays)?.action == .maximize)
  #expect(Edges.zone(x: 3, y: 3, in: displays)?.action == .topLeft)
  #expect(Edges.zone(x: 700, y: 3, in: displays)?.action == .maximize)
  #expect(Edges.zone(x: 2, y: 899, in: displays)?.action == .bottomLeft)
  #expect(Edges.zone(x: 720, y: 899, in: displays) == nil)
  #expect(Edges.zone(x: 720, y: 450, in: displays) == nil)
  #expect(Edges.zone(x: 5, y: 450, in: displays) == nil)
  #expect(Edges.zone(x: -50, y: 450, in: displays) == nil)
  #expect(try #require(Edges.zone(x: 4000, y: 700, in: displays)).action == .rightHalf)
  #expect(try #require(Edges.zone(x: 1440, y: 700, in: displays)).display == external)
}

@Test func `only a refusal asks the person to act, never an app that timed out`() {
  #expect(Miss(accessibilityError: -25211) == .refused)
  #expect(Miss(accessibilityError: -25204) == .noAnswer)
  for code in Int32(-25300)...0 where code != -25211 {
    #expect(Miss(accessibilityError: code) != .refused, "\(code)")
  }
}

func place(
  _ planner: inout Planner, _ action: Action, pid: Int32, window: Box, displays: [Display], host: Display? = nil
) throws -> Box {
  let frame = planner.plan(action, pid: pid, window: window, displays: displays, host: host)
  return try #require(frame)
}
