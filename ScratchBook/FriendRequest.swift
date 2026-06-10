//
//  FriendRequest.swift
//  ScratchBook
//
//  Created by Nikhita Meka on 4/8/26.
//

import Foundation
import FirebaseFirestore

// The friend requests structure

struct FriendRequest: Codable {
    @DocumentID var id: String?
    let fromUserID: String
    let fromUserName: String
    let toUserID: String
    let status: String
    let timestamp: Timestamp?

    enum CodingKeys: String, CodingKey {
        case id
        case fromUserID
        case fromUserName
        case toUserID
        case status
        case timestamp
    }
}
