"
I am the session of a copied image that works for another one. I start what the system needs to run code, to read files and to use the network, and leave out the command line, the display, the servers and what the user's own packages registered: those belong to the image that was copied.
"
Class {
	#name : 'DsWorkerSession',
	#superclass : 'WorkingSession',
	#category : 'Distributed-Images',
	#package : 'Distributed',
	#tag : 'Images'
}

{ #category : 'accessing' }
DsWorkerSession class >> handlersOfTheCopiedImage [
	"What a worker must not start again: the command line is not for it, it has no display, and the servers, the change log and the clipboard are those of the image that was copied. Pharo 13 registers BasicCommandLineHandler, later versions commandLineHandler."

	^ #( commandLineHandler BasicCommandLineHandler EventManager UIManager AbstractWorldRenderer OSWindowDriver Clipboard OmStoreFactory
	     ZnServer MCGitBasedNetworkRepository MCGitHubRepository )
]

{ #category : 'private' }
DsWorkerSession >> idOf: aSessionHandler [
	"Pharo 13 spells the message handledId."

	^ aSessionHandler perform: ((aSessionHandler respondsTo: #handlerId)
			   ifTrue: [ #handlerId ]
			   ifFalse: [ #handledId ])
]

{ #category : 'startup - shutdown' }
DsWorkerSession >> runStartup: isImageStarting [

	self runList: self workerStartupList do: [ :each | self start: each isImageStarting: isImageStarting ]
]

{ #category : 'startup - shutdown' }
DsWorkerSession >> start: aSessionHandler isImageStarting: isImageStarting [
	"A notice is no error, and nobody is there to read it. Pharo 13 shows one when it does not find the file of its sources, which a worker does not need."

	[ aSessionHandler startup: isImageStarting ]
		on: Notification
		do: [ :notice | notice resume: true ]
]

{ #category : 'accessing' }
DsWorkerSession >> workerStartupList [

	^ manager systemCategory prioritizedList , manager networkCategory prioritizedList reject: [ :each |
		  self class handlersOfTheCopiedImage includes: (self idOf: each) ]
]
