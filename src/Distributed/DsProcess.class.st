"
I am a process of the operating system that runs a Pharo image without a display, started by this image and known by its number.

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
		'log',
		'imageFile'
	],
	#category : 'Distributed-Images',
	#package : 'Distributed',
	#tag : 'Images'
}

{ #category : 'private' }
DsProcess class >> commandOf: pid [
	"Answer the command that started a process, or nil when none has this number."

	| command |
	command := (LibC resultOfCommand: 'ps -ww -o command= -p ' , pid printString) trimBoth.
	^ command ifEmpty: [ nil ] ifNotEmpty: [ command ]
]

{ #category : 'private' }
DsProcess class >> quoted: aString [
	"Answer the string as one word of the shell."

	^ String streamContents: [ :stream |
			  stream nextPut: $'.
			  aString do: [ :each |
					  each = $'
						  ifTrue: [ stream nextPutAll: '''\''''' ]
						  ifFalse: [ stream nextPut: each ] ].
			  stream nextPut: $' ]
]

{ #category : 'instance creation' }
DsProcess class >> startImage: anImageFile memory: bytes arguments: aCollection log: aLogFile [
	"Start a virtual machine like the one that runs this image. Bytes is the size its old space may reach."

	| words output |
	DsLibC uniqueInstance keepOpenFilesFromChildren.
	words := {
		         Smalltalk vm fullPath.
		         '--headless'.
		         ('--maxOldSpaceSize=' , bytes printString).
		         anImageFile fullName } , aCollection.
	output := LibC resultOfCommand: (String streamContents: [ :stream |
				           stream nextPutAll: 'nohup'.
				           words do: [ :word |
						           stream
							           space;
							           nextPutAll: (self quoted: word) ].
				           stream
					           nextPutAll: ' > ';
					           nextPutAll: (self quoted: aLogFile fullName);
					           nextPutAll: ' 2>&1 < /dev/null & echo $!' ]).
	^ self new
		  setPid: output trimBoth asInteger imageFile: anImageFile log: aLogFile;
		  yourself
]

{ #category : 'testing' }
DsProcess >> isRunning [

	^ DsLibC uniqueInstance isRunning: pid
]

{ #category : 'operations' }
DsProcess >> kill [
	"End the process at once. Its number may belong to another process by now: look first."

	self isRunning ifFalse: [ ^ self ].
	(self class commandOf: pid) ifNotNil: [ :command |
		(command includesSubstring: imageFile fullName) ifTrue: [ DsLibC uniqueInstance kill: pid ] ]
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

	| output |
	output := (LibC resultOfCommand: 'ps -o rss= -p ' , pid printString) trimBoth.
	^ output ifNotEmpty: [ output asInteger * 1024 ] ifEmpty: [ nil ]
]

{ #category : 'initialization' }
DsProcess >> setPid: anInteger imageFile: aFileReference log: anotherFileReference [

	pid := anInteger.
	imageFile := aFileReference.
	log := anotherFileReference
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
