"
I am a process on Windows. I hold its handle: as long as I do, no other process gets its number, and I can end this one and no other.

	(DsProcess startImage: anImageFile memory: 536870912 arguments: #( ) log: aLogFile) isRunning

When nobody knows me any more, the handle goes too. The process goes on.
"
Class {
	#name : 'DsWindowsProcess',
	#superclass : 'DsProcess',
	#instVars : [
		'handle'
	],
	#category : 'Distributed-Images',
	#package : 'Distributed',
	#tag : 'Images'
}

{ #category : 'instance creation' }
DsWindowsProcess class >> pid: anInteger log: aLogFile handle: anExternalAddress [

	^ self new
		  setPid: anInteger log: aLogFile;
		  setHandle: anExternalAddress;
		  yourself
]

{ #category : 'testing' }
DsWindowsProcess >> isRunning [

	^ handle isOpen and: [ DsSystem current isAlive: handle address ]
]

{ #category : 'operations' }
DsWindowsProcess >> kill [

	self isRunning ifTrue: [ DsSystem current end: handle address ]
]

{ #category : 'accessing' }
DsWindowsProcess >> residentMemory [

	^ self isRunning ifTrue: [ DsSystem current residentMemoryOf: handle address ]
]

{ #category : 'initialization' }
DsWindowsProcess >> setHandle: anExternalAddress [

	handle := DsWindowsHandle on: anExternalAddress owner: self
]
