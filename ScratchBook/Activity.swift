//
//  Activity.swift
//  ScratchBook
//
//  Created by Grace Choi on 3/9/26.
//

import Foundation

struct Activity: Codable {
    let id: String // The Firestore auto-generated Document ID
    let title: String
    let prepHint: String
    let category: String
    let costLimit: String
    let timeToDo: String
    let expectedTimeToComplete: String
    let tags: [String]
    let fullActivity: String
    var isCompleted: Bool = false
    var scrapbookEntry: ScrapbookEntry? = nil
    
    enum CodingKeys: String, CodingKey {
        case id, title, tags, category
        
        // Firestore Name = "prep_hint", Swift Name = prepHint
        case prepHint = "prep_hint"
        case fullActivity = "full_activity"
        case costLimit = "cost_limit"
        case timeToDo = "time_to_do"
        case expectedTimeToComplete = "expected_time_to_complete"
    }
}
