"
I write a copy of the running image to a file, and say what that copy does when a virtual machine starts it.

The running image goes on as before: I call the snapshot primitive without stopping the session, so that its servers, sockets and windows see nothing. The copy keeps none of its processes, starts only the parts of the system that work without a display, and runs the action.

	(DsImageCopy to: 'copy.image' asFileReference onStart: [ Stdio stdout nextPutAll: 'Hello'; lf; flush ]) write

After an action the copy ends, whatever happened in it.
"
Class {
	#name : 'DsImageCopy',
	#superclass : 'Object',
	#instVars : [
		'file',
		'action'
	],
	#category : 'Distributed-Images',
	#package : 'Distributed',
	#tag : 'Images'
}

{ #category : 'instance creation' }
DsImageCopy class >> to: aFileReference onStart: aBlock [

	^ self new
		  setFile: aFileReference action: aBlock;
		  yourself
]

{ #category : 'private - in the copy' }
DsImageCopy >> beginInCopy [
	"The process that runs this belongs to the copied image, with its error handlers and its unwind blocks: leave it where it is and work in a new one."

	[ self runInCopy ] forkAt: Processor lowIOPriority named: 'Start of the copied image'.
	Processor activeProcess suspend
]

{ #category : 'private - in the copy' }
DsImageCopy >> isLeft: aProcess [

	^ (aProcess == Processor activeProcess or: [
		   aProcess priority = Processor timingPriority or: [ aProcess isTerminated or: [ aProcess isSuspended ] ] ]) not
]

{ #category : 'private - in the copy' }
DsImageCopy >> leaveChangeLog [
	"The log of the code changes belongs to the image that was copied. Do not send disable to it: that writes to the log first, and creates a directory for it next to the copy, which fails when another copy does so at the same moment."

	Smalltalk globals at: #EpMonitor ifPresent: [ :class |
			class hasCurrent ifTrue: [
					| monitor |
					monitor := class current.
					{
						monitor systemAnnouncer.
						monitor jobAnnouncer } do: [ :each | each ifNotNil: [ each unsubscribe: monitor ] ] ] ]
]

{ #category : 'private - in the copy' }
DsImageCopy >> leaveProcesses [
	"Suspend the processes that were running in the copied image. They are not terminated: that would run their unwind blocks, which belong to the other image and may close or delete what it still uses. The session starts the processes of the system again, except the one that ends delays: it expects to be told of a snapshot, and then goes on."

	Delay shutDown.
	Process allSubInstances do: [ :process |
			(self isLeft: process) ifTrue: [
					[ process suspend ]
						on: Error
						do: [ :error | "It was between two states: it does not run" ] ] ]
]

{ #category : 'private - in the copy' }
DsImageCopy >> leaveSourceFiles [
	"The files of the sources and of the changes belong to the image that was copied. A copy that starts would open or create its own, which several cannot do at the same moment, and which only one could write on Windows. Pharo 13 has no class that stands for having none."

	self class environment
		at: #NoSourcesManager
		ifPresent: [ :class | (self class environment at: #SourcesManager) current: class new ]
		ifAbsent: [ self class environment at: #SourceFiles put: (self class environment at: #SourceFileArray) new ]
]

{ #category : 'private - in the copy' }
DsImageCopy >> runInCopy [

	[
		[
			self leaveProcesses.
			DsPool forgetRunning.
			DsOpenSSL forgetSession.
			DsBlockCheck forgetSession.
			self startSession.
			DsSystem current copyHasStarted.
			action value ]
			on: Error
			do: [ :error | DsWorker print: error ] ] ensure: [ Smalltalk quitPrimitive ]
]

{ #category : 'initialization' }
DsImageCopy >> setFile: aFileReference action: aBlock [

	file := aFileReference.
	action := aBlock
]

{ #category : 'private' }
DsImageCopy >> snapshot [
	"Answer true in the copy, when a virtual machine starts it, and false here."

	| path isCopy |
	path := Smalltalk imagePath.
	isCopy := false.
	Smalltalk imagePath: file fullName.
	[
		isCopy := (SnapshotOperation basicNew
			           initialize;
			           yourself) snapshotPrimitive ] ensure: [ isCopy ifFalse: [ Smalltalk imagePath: path ] ].
	^ isCopy
]

{ #category : 'private - in the copy' }
DsImageCopy >> startSession [

	UIManager default: NonInteractiveUIManager new.
	SessionManager default installSession: (DsWorkerSession new
			 manager: SessionManager default;
			 yourself).
	self
		leaveChangeLog;
		leaveSourceFiles.
	SessionManager default currentSession start: true
]

{ #category : 'writing' }
DsImageCopy >> write [
	"Write the copy and answer its file. The image is stopped while the virtual machine writes, and at no other moment."

	self snapshot ifTrue: [ self beginInCopy ].
	^ file
]
