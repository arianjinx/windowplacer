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

@Test func `fourths and sixths tile the area exactly`() {
  for width in [1001.0, 1440, 2561] {
    let area = Box(x: 7, y: 25, width: width, height: 875)
    let fourths = [Action.firstFourth, .secondFourth, .thirdFourth, .lastFourth].map { Placement.steps($0, in: area)[0] }
    #expect(fourths.first?.x == area.x && fourths.last?.maxX == area.maxX)
    #expect(zip(fourths, fourths.dropFirst()).allSatisfy { $0.maxX == $1.x })
    let sixths = [Action.topLeftSixth, .topCenterSixth, .topRightSixth, .bottomLeftSixth, .bottomCenterSixth,
      .bottomRightSixth].map { Placement.steps($0, in: area)[0] }
    #expect(sixths.map(\.area).reduce(0, +) == area.area)
    #expect(sixths[0].maxX == sixths[1].x && sixths[1].maxX == sixths[2].x && sixths[2].maxX == area.maxX)
    #expect(sixths[0].maxY == sixths[3].y && sixths[3].maxY == area.maxY)
  }
}

@Test func `a gap keeps neighbours exactly that far apart and from every edge`() {
  for gap in [1.0, 7, 10] {
    let area = Box(x: 0, y: 25, width: 1441, height: 875)
    let left = Placement.steps(.leftHalf, in: area, gap: gap)[0]
    let right = Placement.steps(.rightHalf, in: area, gap: gap)[0]
    #expect(left.x == area.x + gap && right.maxX == area.maxX - gap)
    #expect(right.x - left.maxX == gap)
    #expect(left.y == area.y + gap && left.maxY == area.maxY - gap)
    let thirds = [Action.leftThird, .centerThird, .rightThird].map { Placement.steps($0, in: area, gap: gap)[0] }
    #expect(thirds[1].x - thirds[0].maxX == gap && thirds[2].x - thirds[1].maxX == gap)
    let top = Placement.steps(.topLeft, in: area, gap: gap)[0], bottom = Placement.steps(.bottomLeft, in: area, gap: gap)[0]
    #expect(bottom.y - top.maxY == gap)
  }
}

@Test func `edge moves keep the size and stretches keep the other side`() throws {
  let window = Box(x: 300, y: 200, width: 400, height: 300)
  #expect(Placement.pinned(.moveLeft, window, in: screen) == Box(x: 0, y: 200, width: 400, height: 300))
  #expect(Placement.pinned(.moveRight, window, in: screen) == Box(x: 1040, y: 200, width: 400, height: 300))
  #expect(Placement.pinned(.moveUp, window, in: screen) == Box(x: 300, y: 25, width: 400, height: 300))
  #expect(Placement.pinned(.moveDown, window, in: screen) == Box(x: 300, y: 600, width: 400, height: 300))
  #expect(Placement.pinned(.maximizeWidth, window, in: screen) == Box(x: 0, y: 200, width: 1440, height: 300))
  #expect(Placement.pinned(.maximizeHeight, window, in: screen) == Box(x: 300, y: 25, width: 400, height: 875))
  #expect(Placement.pinned(.leftHalf, window, in: screen) == nil)
}

@Test func `a comfortable size is centred and capped`() {
  #expect(Placement.comfortable(in: screen) == Box(x: 288, y: 134, width: 864, height: 656))
  let big = Box(x: 0, y: 0, width: 3000, height: 2000)
  #expect(Placement.comfortable(in: big) == Box(x: 988, y: 616, width: 1024, height: 768))
}
