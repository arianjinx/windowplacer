import Testing
import PlacerCore

let screen = Box(x: 0, y: 25, width: 1440, height: 875)

@Test func `halves split the area exactly`() {
  #expect(Placement.steps(.leftHalf, in: screen)[0] == Box(x: 0, y: 25, width: 720, height: 875))
  #expect(Placement.steps(.rightHalf, in: screen)[0] == Box(x: 720, y: 25, width: 720, height: 875))
  #expect(Placement.steps(.topHalf, in: screen)[0] == Box(x: 0, y: 25, width: 1440, height: 438))
  #expect(Placement.steps(.bottomHalf, in: screen)[0] == Box(x: 0, y: 463, width: 1440, height: 437))
}

@Test func `a half steps to a third and then two thirds`() {
  let steps = Placement.steps(.leftHalf, in: screen)
  #expect(steps.map(\.width) == [720, 480, 960])
  let right = Placement.steps(.rightHalf, in: screen)
  #expect(right.map(\.x) == [720, 960, 480])
  #expect(right.map(\.maxX) == [1440, 1440, 1440])
}

@Test func `an odd width leaves no gap and no overlap between thirds`() {
  for width in [1001.0, 1366, 1511, 2561] {
    let area = Box(x: 3, y: 0, width: width, height: 777)
    let left = Placement.steps(.leftThird, in: area)[0]
    let middle = Placement.steps(.centerThird, in: area)[0]
    let right = Placement.steps(.rightThird, in: area)[0]
    #expect(left.x == area.x)
    #expect(left.maxX == middle.x)
    #expect(middle.maxX == right.x)
    #expect(right.maxX == area.maxX)
    #expect(Placement.steps(.leftTwoThirds, in: area)[0].maxX == middle.maxX)
    #expect(Placement.steps(.rightTwoThirds, in: area)[0].x == middle.x)
  }
}

@Test func `four quarters tile the area`() {
  let area = Box(x: 0, y: 33, width: 1281, height: 801)
  let quarters = [Action.topLeft, .topRight, .bottomLeft, .bottomRight].map { Placement.steps($0, in: area)[0] }
  #expect(quarters.map(\.area).reduce(0, +) == area.area)
  #expect(quarters[0].maxX == quarters[1].x)
  #expect(quarters[0].maxY == quarters[2].y)
  #expect(quarters[3].maxX == area.maxX && quarters[3].maxY == area.maxY)
}

@Test func `maximize fills the area and center and next display have no fixed frame`() {
  #expect(Placement.steps(.maximize, in: screen) == [screen])
  #expect(Placement.steps(.center, in: screen).isEmpty)
  #expect(Placement.steps(.nextDisplay, in: screen).isEmpty)
}

@Test func `center keeps the size and puts the window in the middle`() {
  let window = Box(x: 10, y: 40, width: 400, height: 300)
  #expect(Placement.centered(window, in: screen) == Box(x: 520, y: 312, width: 400, height: 300))
  let huge = Box(x: 0, y: 0, width: 5000, height: 4000)
  #expect(Placement.centered(huge, in: screen) == screen)
}

@Test func `a window carried to another display keeps its share of the screen`() {
  let from = Box(x: 0, y: 25, width: 1440, height: 875)
  let to = Box(x: 1440, y: 0, width: 2880, height: 1750)
  let half = Box(x: 720, y: 25, width: 720, height: 875)
  #expect(Placement.carried(half, from: from, to: to) == Box(x: 2880, y: 0, width: 1440, height: 1750))
  let tiny = Box(x: 1400, y: 880, width: 40, height: 20)
  let moved = Placement.carried(tiny, from: from, to: Box(x: 1440, y: 0, width: 100, height: 100))
  #expect(moved.isInside(Box(x: 1440, y: 0, width: 100, height: 100)))
}

@Test func `a shrinking window changes size first and a growing one changes position first`() {
  let current = Box(x: 0, y: 0, width: 800, height: 600)
  #expect(Placement.order(from: current, to: Box(x: 0, y: 0, width: 400, height: 600)) == .sizeFirst)
  #expect(Placement.order(from: current, to: Box(x: 900, y: 0, width: 1000, height: 600)) == .positionFirst)
  #expect(Placement.order(from: current, to: Box(x: 0, y: 0, width: 400, height: 700)) == .positionFirst)
}

@Test func `flipping between AppKit and Accessibility space is its own inverse`() {
  let box = Box(x: 12, y: 40, width: 300, height: 200)
  let flipped = Space.flipped(box, primaryHeight: 900)
  #expect(flipped == Box(x: 12, y: 660, width: 300, height: 200))
  #expect(Space.flipped(flipped, primaryHeight: 900) == box)
}
