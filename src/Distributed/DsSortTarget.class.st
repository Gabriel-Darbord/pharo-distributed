"
I keep elements, sort them and write them as a run, each time that they grow too large for the memory and at the end.
"
Class {
	#name : 'DsSortTarget',
	#superclass : 'DsTarget',
	#instVars : [
		'elements',
		'writer'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'accessing' }
DsSortTarget >> adder [

	^ [ :each |
		  elements addLast: each.
		  ((elements size bitAnd: 255) = 0 and: [ run isMemoryShort ]) ifTrue: [ self writeRun ] ]
]

{ #category : 'operations' }
DsSortTarget >> finish [

	self writeRun.
	writer close.
	writer keepFile.
	^ writer stored
]

{ #category : 'operations' }
DsSortTarget >> open [

	elements := OrderedCollection new.
	writer := DsRunWriter in: run order: output order
]

{ #category : 'private' }
DsSortTarget >> writeRun [

	| array |
	array := elements asArray.
	elements := OrderedCollection new.
	run counters rowsWritten: run counters rowsWritten + array size.
	writer writeRun: array
]
