"
I say that the memory is short each time that I was asked some number of times, so that a test sees what a task does then without filling an image.
"
Class {
	#name : 'DsShortMemory',
	#superclass : 'Object',
	#instVars : [
		'period',
		'count'
	],
	#category : 'Distributed-Tests-Core',
	#package : 'Distributed-Tests',
	#tag : 'Core'
}

{ #category : 'initialization' }
DsShortMemory >> initialize [

	super initialize.
	period := 1.
	count := 0
]

{ #category : 'testing' }
DsShortMemory >> isShort [

	count := count + 1.
	^ count \\ period = 0
]

{ #category : 'accessing' }
DsShortMemory >> kept: bytes [
	"It is short whatever is kept."

	
]

{ #category : 'accessing' }
DsShortMemory >> period: anInteger [

	period := anInteger
]

{ #category : 'accessing' }
DsShortMemory >> used [

	^ 0
]
