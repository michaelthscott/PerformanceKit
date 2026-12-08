//
//  AssetManager.swift
//  PerformanceKit
//
//  Created by Michael Scott on 22/11/2023.
//

import Foundation
#if canImport(AppKit)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif

/// A failure to read a data asset.
public enum AssetError: Error, CustomStringConvertible {
    /// The bundle has no data asset with the given name.
    case missing(name: String)

    public var description: String {
        switch self {
        case .missing(let name):
            "No data asset named \"\(name)\""
        }
    }
}

/// The data held in a data asset.
/// - Throws: `AssetError.missing` if there's no such asset.
public func assetData(_ name: String, from bundle: Bundle) throws -> Data {
    guard let asset = NSDataAsset(name: name, bundle: bundle) else {
        throw AssetError.missing(name: name)
    }
    return asset.data
}

/// Decodes the JSON held in a data asset.
/// - Parameters:
///   - name: The name of the data asset.
///   - bundle: The bundle holding the asset.
/// - Returns: The decoded value. To decode an array, give an array type.
/// - Throws: `AssetError.missing` if there's no such asset, or the `DecodingError` if it can't be decoded.
public func decodeAsset<Asset: Decodable>(_ name: String, from bundle: Bundle) throws -> Asset {
    try JSONDecoder().decode(Asset.self, from: assetData(name, from: bundle))
}
