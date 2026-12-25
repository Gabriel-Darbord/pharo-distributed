"
I test what the library asks from the operating system. The tests are the same on each: a test that knows on which one it runs would hide a difference that the library must hide.
"
Class {
	#name : 'DsSystemTest',
	#superclass : 'TestCase',
	#instVars : [
		'system',
		'directory'
	],
	#category : 'Distributed-Tests-System',
	#package : 'Distributed-Tests',
	#tag : 'System'
}

{ #category : 'running' }
DsSystemTest >> setUp [

	super setUp.
	system := DsSystem current.
	directory := (FileLocator temp asFileReference / ('distributed-' , UUID new asString)) ensureCreateDirectory
]

{ #category : 'helpers' }
DsSystemTest >> start: aBlock during: anotherBlock [
	"Run the first block in another process, a copy of this image, and give that process to the second one."

	| process |
	process := DsProcess
		           startImage: (DsImageCopy to: directory / 'copy.image' onStart: aBlock) write
		           memory: 512 * 1024 * 1024
		           arguments: #( 'command' 'with space' 'a "quote"' 'ends with \' '' )
		           log: directory / 'copy.log'.
	[ anotherBlock value: process ] ensure: [
			process kill.
			self waitUntil: [ process isRunning not ] ]
]

{ #category : 'running' }
DsSystemTest >> tearDown [

	system insist: [ directory ensureDeleteAll ].
	super tearDown
]

{ #category : 'tests' }
DsSystemTest >> testArgumentsArriveAsTheyAre [

	| file |
	file := directory / 'arguments'.
	self
		start: [
				file writeStreamDo: [ :stream |
						Smalltalk arguments do: [ :each |
								stream
									nextPutAll: each;
									lf ] ] ]
		during: [ :process | self waitUntil: [ process isRunning not ] ].
	self assert: file contents equals: (String lf join: #( 'with space' 'a "quote"' 'ends with \' '' '' ))
]

{ #category : 'tests' }
DsSystemTest >> testCanLoad [

	self deny: (system canLoad: 'there-is-no-such-library')
]

{ #category : 'tests' }
DsSystemTest >> testCommandOf [

	self start: [ 1 hour wait ] during: [ :process |
			self assert: ((system commandOf: process pid) includesSubstring: 'copy.image').
			process kill.
			self waitUntil: [ process isRunning not ] ]
]

{ #category : 'tests' }
DsSystemTest >> testKill [

	self start: [ 1 hour wait ] during: [ :process |
			self assert: process isRunning.
			self assert: process residentMemory > 1000000.
			self assert: (system isRunning: process pid).
			process kill.
			self waitUntil: [ process isRunning not ].
			self waitUntil: [ (system isRunning: process pid) not ].
			self assert: process residentMemory isNil.
			process kill ]
]

{ #category : 'tests' }
DsSystemTest >> testKillByNumber [

	self start: [ 1 hour wait ] during: [ :process |
			system kill: process pid.
			self waitUntil: [ process isRunning not ] ]
]

{ #category : 'tests' }
DsSystemTest >> testLogHasWhatTheProcessPrints [

	self
		start: [
				Stdio stdout
					nextPutAll: 'printed';
					flush ]
		during: [ :process |
				self waitUntil: [ process isRunning not ].
				self assert: (process logText endsWith: 'printed') ]
]

{ #category : 'tests' }
DsSystemTest >> testMakePrivate [

	self deny: (system isPrivate: directory).
	system makePrivate: directory.
	self assert: (system isPrivate: directory).
	directory / 'mine' writeStreamDo: [ :stream | stream nextPutAll: 'I may still write' ].
	self assert: (directory / 'mine') contents equals: 'I may still write'
]

{ #category : 'tests' }
DsSystemTest >> testRandomBytes [

	self assert: (system randomBytes: 32) size equals: 32.
	self deny: (system randomBytes: 32) equals: (system randomBytes: 32)
]

{ #category : 'tests' }
DsSystemTest >> testThisProcessIsRunning [

	self assert: (system isRunning: system processId).
	self assert: (system isRunning: system processId since: DateAndTime now)
]

{ #category : 'helpers' }
DsSystemTest >> waitUntil: aBlock [

	| end |
	end := Time millisecondClockValue + 30000.
	[ aBlock value ] whileFalse: [
			self assert: Time millisecondClockValue < end description: 'It took too long'.
			10 milliSeconds wait ]
]
