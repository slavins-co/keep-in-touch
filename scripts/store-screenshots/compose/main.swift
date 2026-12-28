//
//  main.swift
//  compose <captures-dir> <output-dir> [folder ...]
//

import SwiftUI

let arguments = CommandLine.arguments
guard arguments.count >= 3 else {
    print("usage: compose <captures-dir> <output-dir> [folder ...]")
    exit(64)
}

try MainActor.assumeIsolated {
    Capture.folder = URL(fileURLWithPath: arguments[1])
    let output = URL(fileURLWithPath: arguments[2]), only = Set(arguments.dropFirst(3))
    let sets: [(String, [(String, AnyView)])] = [
        ("mail", mailFrames), ("special-issue", issueFrames), ("letter", letterFrames),
    ]
    for (folder, frames) in sets where only.isEmpty || only.contains(folder) {
        for (name, frame) in frames {
            try write(frame, to: output.appendingPathComponent("\(folder)/\(name).png"))
        }
        print("composed \(folder): \(frames.count)")
    }
}
