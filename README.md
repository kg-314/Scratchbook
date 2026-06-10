# ScratchBook

An iOS scrapbook app for logging activities with photos and sharing them with friends. Built with Swift/UIKit and Firebase by a team of 4 for CS 371L (iOS Mobile Computing) at UT Austin.

## Features

- Email/password authentication with Firebase Auth, with new-user records persisted to Firestore
- Photo capture and upload pipeline (AVFoundation + async URLSession), with image URLs stored in Firestore and user-facing upload failure handling
- Activity logging and scrapbook entries across 14 screens
- Friend requests and a friends list backed by Firestore

## My contributions (Kevin Gibbs)

Authentication (login/sign-up/profile setup), the media upload pipeline, and app-wide navigation — including fixing retained-view-controller leaks by replacing circular segues with unwind segues.

## Running it

1. Clone the repo and open `ScratchBook.xcodeproj` in Xcode.
2. Create a Firebase project, register an iOS app with bundle ID `cs371L.ScratchBook`, and drop your `GoogleService-Info.plist` into `ScratchBook/` (it's gitignored).
3. Copy `ScratchBook/Secrets.example.swift` to `ScratchBook/Secrets.swift`, add it to the target in Xcode, and fill in your [imgbb API key](https://api.imgbb.com/).
4. Build and run.

## Screenshots

<!-- TODO: add 2–3 simulator screenshots here -->
