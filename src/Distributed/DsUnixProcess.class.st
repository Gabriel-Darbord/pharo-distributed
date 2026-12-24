"
I am a process on Unix, which I only know by its number.

	(DsProcess startImage: anImageFile memory: 536870912 arguments: #( ) log: aLogFile) isRunning
"
Class {
	#name : 'DsUnixProcess',
	#superclass : 'DsProcess',
	#instVars : [
		'imageFile'
	],
	#category : 'Distributed-Images',
	#package : 'Distributed',
	#tag : 'Images'
}

{ #category : 'instance creation' }
DsUnixProcess class >> pid: anInteger log: aLogFile imageFile: anImageFile [

	^ self new
		  setPid: anInteger log: aLogFile;
		  setImageFile: anImageFile;
		  yourself
]

{ #category : 'testing' }
DsUnixProcess >> isRunning [

	^ DsSystem current isRunning: pid
]

{ #category : 'operations' }
DsUnixProcess >> kill [
	"The number may belong to another process by now: look first."

	self isRunning ifFalse: [ ^ self ].
	(DsSystem current commandOf: pid) ifNotNil: [ :command |
		(command includesSubstring: imageFile fullName) ifTrue: [ DsSystem current kill: pid ] ]
]

{ #category : 'accessing' }
DsUnixProcess >> residentMemory [

	| output |
	output := (LibC resultOfCommand: 'ps -o rss= -p ' , pid printString) trimBoth.
	^ output ifNotEmpty: [ output asInteger * 1024 ] ifEmpty: [ nil ]
]

{ #category : 'initialization' }
DsUnixProcess >> setImageFile: aFileReference [

	imageFile := aFileReference
]
