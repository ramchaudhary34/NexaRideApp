//
//  Item.swift
//  NexaRideApp
//
//  Created by Ram Rrakash Chaudhary on 10/12/2026.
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
