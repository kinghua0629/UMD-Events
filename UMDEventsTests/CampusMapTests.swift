import CoreGraphics
import Foundation
import ImageIO
import SwiftData
import Testing
import UniformTypeIdentifiers

@testable import UMDEvents

struct CampusMapTests {
    @Test func bundledBuildingsAreValid() {
        let all = CampusBuilding.all
        #expect(all.count > 140)
        #expect(Set(all.map(\.id)).count == all.count)
        let codes = all.map(\.code).filter { !$0.isEmpty }
        #expect(Set(codes).count == codes.count)
        #expect(all.allSatisfy { (38.97...39.01).contains($0.latitude) && (-76.97 ... -76.92).contains($0.longitude) })
        for kind in CampusBuilding.Kind.allCases { #expect(all.contains { $0.kind == kind }) }
    }

    @Test(arguments: [
        ("Grand Ballroom, Adele H. Stamp Student Union", "163"), ("STAMP Colony Ballroom 2203", "163"),
        ("Baltimore Room, Stamp", "163"), ("Steps of McKeldin", "035"), ("McKeldin Mall", "D106"),
        ("XR Lab - AVW 4176", "115"), ("Stephen M. Schanwald Pavilion at XFINITY Center", "360"),
        ("UMD Hillel", "C105"), ("Queen Annes Hall", "061"), ("Jimenez Hall 0105", "034"), ("IRB0324", "432"),
    ])
    func findsTheBuildingOfAnEvent(location: String, id: String) {
        #expect(CampusBuilding.matching(location: location)?.id == id)
    }

    @Test(arguments: [
        "", "Online", "College Park, MD", "The Ohio State University", "Crystal Gateway Marriott",
        "3700 Candlers Mountain Rd, Lynchburg, VA 24502", "Central Presbyterian Church", "KEY SPEAKERS", "Stampede Grill",
    ])
    func leavesOtherPlacesToAppleMaps(location: String) {
        #expect(CampusBuilding.matching(location: location) == nil)
    }

    @Test func findsClassrooms() {
        #expect(CampusBuilding.classroom("IRB 0324")?.name == "Brendan Iribe Center")
        #expect(CampusBuilding.classroom("ATL 2400")?.name == "Atlantic Building")
        #expect(CampusBuilding.classroom("TBA") == nil)
        #expect(CampusBuilding.classroom("") == nil)
    }

    @Test func searchesNamesCodesAndNumbers() {
        #expect(CampusBuilding.search("irb").first?.id == "432")
        #expect(CampusBuilding.search("key").first?.code == "KEY")
        #expect(CampusBuilding.search("jimenez").map(\.id) == ["034"])
        #expect(CampusBuilding.search("432").map(\.id) == ["432"])
        #expect(CampusBuilding.search("comcast").map(\.id) == ["360"])
        #expect(!CampusBuilding.search("art").contains { $0.name == "Martin Hall" })
        #expect(CampusBuilding.search("  ").isEmpty)
        #expect(CampusBuilding.search("zzz").isEmpty)
    }
}

struct StoryImageTests {
    private func png(width: Int, height: Int) throws -> Data {
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let data = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, try #require(context.makeImage()), nil)
        try #require(CGImageDestinationFinalize(destination))
        return data as Data
    }

    @Test func shrinksPhotosAndRejectsOtherData() throws {
        let small = try #require(ImageLoader.downsample(png(width: 1920, height: 1080), maxPixel: 300))
        #expect(small.width == 300)
        #expect((168...169).contains(small.height))
        #expect(ImageLoader.downsample(Data("<html></html>".utf8), maxPixel: 300) == nil)
    }

    @Test func fetchesThePageOfAStoryWithoutAPhoto() throws {
        let source = try #require(DefaultSources.all.first { $0.category == .news })
        let long = String(repeating: "word ", count: 200)
        func article(image: URL?) -> Article {
            Article(item: FetchedItem(sourceID: source.id, guid: "1", title: "Story", link: URL(string: "https://example.com/a"),
                                      published: .now, summary: "Summary", content: long, imageURL: image), source: source)
        }
        #expect(article(image: nil).needsPageFetch)
        #expect(!article(image: URL(string: "https://example.com/a.jpg")).needsPageFetch)
    }
}
