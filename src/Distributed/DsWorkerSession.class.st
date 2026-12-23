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
	"What a worker must not start again: the command line is not for it, it has no display, and the servers, the change log and the clipboard are those of the image that was copied."

	^ #( commandLineHandler EventManager UIManager AbstractWorldRenderer OSWindowDriver Clipboard OmStoreFactory ZnServer MCGitBasedNetworkRepository
	     MCGitHubRepository )
]

{ #category : 'private - running' }
DsWorkerSession >> runStartup: isImageStarting [

	self runList: self workerStartupList do: [ :each | each startup: isImageStarting ]
]

{ #category : 'accessing' }
DsWorkerSession >> workerStartupList [

	^ manager systemCategory prioritizedList , manager networkCategory prioritizedList reject: [ :each |
		  self class handlersOfTheCopiedImage includes: each handlerId ]
]
