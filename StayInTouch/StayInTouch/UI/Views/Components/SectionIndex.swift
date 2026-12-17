//
//  SectionIndex.swift
//  KeepInTouch
//
//  When the system A-Z section index (`sectionIndexLabel`,
//  `listSectionIndexVisibility`, iOS 26) shows on the Contacts tab and the
//  Add Contacts picker (P30, #458). Replaces the custom SectionIndexView.
//

import SwiftUI

enum SectionIndex {
    /// Visible only with two or more sections to jump between, and not
    /// while `suppressed` (the Contacts tab in select mode).
    static func visibility(sectionCount: Int, suppressed: Bool = false) -> Visibility {
        sectionCount > 1 && !suppressed ? .visible : .hidden
    }
}
