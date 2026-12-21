//
//  Item.swift
//  SuperFlowVoiceTyping
//
//  Created by Mishva on 21/12/26.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
