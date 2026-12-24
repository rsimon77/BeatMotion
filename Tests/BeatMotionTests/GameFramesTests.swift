import CoreGraphics
import Testing
@testable import BeatMotion

@Suite struct GameFramesTests {
    private let sizes = [CGSize(width: 1280, height: 800), CGSize(width: 1920, height: 1080),
                         CGSize(width: 2560, height: 1440)]

    @Test func nothingLeavesTheWindowOrCoversTheVideo() {
        for size in sizes {
            for place in [GameFrames.Video.large, .corner, .hidden, .absent] {
                for camera in [true, false] {
                    for dancing in [true, false] {
                        let frames = GameFrames(size: size, video: place, showsCamera: camera, isDancing: dancing)
                        let window = CGRect(origin: .zero, size: size)
                        for rect in [frames.video, frames.dancers].compactMap({ $0 }) {
                            #expect(window.contains(rect))
                        }
                        if let video = frames.video, let dancers = frames.dancers {
                            #expect(!video.intersects(dancers))
                        }
                    }
                }
            }
        }
    }

    @Test func largeVideoStaysWhereItWas() {
        let frames = GameFrames(size: sizes[1], video: .large, showsCamera: true, isDancing: true)
        #expect(frames.columnWidth == 1920 * 0.33)
        #expect(frames.video == CGRect(x: 1920 - 1920 * 0.33 + 16, y: 16,
                                       width: 1920 * 0.33 - 32, height: (1920 * 0.33 - 32) * 9 / 16))
    }

    @Test func switchedOffYouTubeIsExactlyTheMinimumInTheCorner() {
        for size in sizes {
            for camera in [true, false] {
                for dancing in [true, false] {
                    let frames = GameFrames(size: size, video: .corner, showsCamera: camera, isDancing: dancing)
                    #expect(frames.video == CGRect(x: size.width - 216, y: size.height - 216,
                                                   width: 200, height: 200))
                }
            }
        }
    }

    @Test func theColumnOnlyExistsWhenItHasSomething() {
        func width(_ place: GameFrames.Video, camera: Bool, dancing: Bool = true) -> CGFloat {
            GameFrames(size: sizes[0], video: place, showsCamera: camera, isDancing: dancing).columnWidth
        }
        #expect(width(.large, camera: false) == 512)
        #expect(width(.corner, camera: true) == 512)
        #expect(width(.corner, camera: false) == 0)
        #expect(width(.hidden, camera: true) == 512)
        #expect(width(.hidden, camera: false) == 0)
        #expect(width(.absent, camera: true) == 0)
        // Táncon kívül a kis lejátszónak keskeny sáv marad, hogy ne takarjon gombot.
        #expect(width(.corner, camera: true, dancing: false) == 232)
        #expect(width(.hidden, camera: true, dancing: false) == 0)
    }
}
