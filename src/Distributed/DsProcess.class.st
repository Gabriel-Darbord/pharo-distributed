"
I am a process of the operating system that runs a Pharo image without a display, started by this image and known by its number. My subclasses watch and end it as their system does.

	process := DsProcess
		startImage: 'copy.image' asFileReference
		memory: 512 * 1024 * 1024
		arguments: #( 'one' 'two' )
		log: 'copy.log' asFileReference.
	process isRunning.
	process kill

What the process prints goes to the log. The process does not get the open files and sockets of this image.
"
Class {
	#name : 'DsProcess',
	#superclass : 'Object',
	#instVars : [
		'pid',
		'log'
	],
	#category : 'Distributed-Images',
	#package : 'Distributed',
	#tag : 'Images'
}

{ #category : 'instance creation' }
DsProcess class >> startCopy: anImageFile memory: bytes arguments: aCollection log: aLogFile group: aGroupOrNil [
	"As #startImage:memory:arguments:log:group:, for an image that a DsImageCopy wrote."

	^ DsSystem current
		  startCopy: (self wordsFor: anImageFile memory: bytes arguments: aCollection)
		  image: anImageFile
		  log: aLogFile
		  group: aGroupOrNil
]

{ #category : 'instance creation' }
DsProcess class >> startImage: anImageFile memory: bytes arguments: aCollection log: aLogFile [
	"Start a virtual machine like the one that runs this image. Bytes is the size its old space may reach."

	^ self startImage: anImageFile memory: bytes arguments: aCollection log: aLogFile group: nil
]

{ #category : 'instance creation' }
DsProcess class >> startImage: anImageFile memory: bytes arguments: aCollection log: aLogFile group: aGroupOrNil [
	"The process belongs to the DsProcessGroup, which is open."

	^ DsSystem current
		  start: (self wordsFor: anImageFile memory: bytes arguments: aCollection)
		  image: anImageFile
		  log: aLogFile
		  group: aGroupOrNil
]

{ #category : 'private' }
DsProcess class >> wordsFor: anImageFile memory: bytes arguments: aCollection [

	^ {
		  Smalltalk vm fullPath.
		  '--headless'.
		  ('--maxOldSpaceSize=' , bytes printString).
		  anImageFile fullName } , aCollection
]

{ #category : 'testing' }
DsProcess >> isRunning [

	^ self subclassResponsibility
]

{ #category : 'operations' }
DsProcess >> kill [
	"End the process at once, and no other one that may have its number by now."

	self subclassResponsibility
]

{ #category : 'accessing' }
DsProcess >> log [

	^ log
]

{ #category : 'accessing' }
DsProcess >> logText [
	"Answer the end of what the process printed."

	log exists ifFalse: [ ^ '' ].
	^ self shortened: (log binaryReadStreamDo: [ :stream |
				   stream position: (stream size - 200000 max: 0).
				   (ZnCharacterEncoder utf8
					    beLenient;
					    yourself) decodeBytes: stream upToEnd ])
]

{ #category : 'accessing' }
DsProcess >> pid [

	^ pid
]

{ #category : 'printing' }
DsProcess >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: pid;
		nextPut: $)
]

{ #category : 'accessing' }
DsProcess >> residentMemory [
	"Answer the bytes of memory the system gives the process, or nil when it has ended."

	^ self subclassResponsibility
]

{ #category : 'initialization' }
DsProcess >> setPid: anInteger log: aFileReference [

	pid := anInteger.
	log := aFileReference
]

{ #category : 'private' }
DsProcess >> shortened: aText [
	"A virtual machine that crashes prints the stack of each process and much more. The first lines say what stopped it, and the first stack is that of the process that ran."

	| end |
	end := aText findString: 'C stack backtrace'.
	end = 0 ifTrue: [ ^ aText last: (aText size min: 4000) ].
	^ String streamContents: [ :stream |
			  | before |
			  before := (aText first: end - 1) trim.
			  stream nextPutAll: (before last: (before size min: 2000)).
			  ((aText allButFirst: end) lines copyAfter: 'All Smalltalk process stacks (active first):') doWithIndex: [ :line :index |
					  index <= 15 ifTrue: [
							  stream
								  lf;
								  nextPutAll: line ] ] ]
]
