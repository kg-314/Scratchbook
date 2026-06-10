//
//  ScrapbookEntry.swift
//  ScratchBook
//
//  Created by Jason Tran on 4/4/26.
//

import Foundation

struct ScrapbookEntry {
    let documentID: String
    let userId: String
    let activityId: String
    let photoUrl: String
    let caption: String
    let rating: Int
    let timestamp: Date
    
    // Default value to hold the title before we fetch it using the activityId
    var activityTitle: String = "Loading..."
}
