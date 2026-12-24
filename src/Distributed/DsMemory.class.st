"
I tell when the objects of this image take more memory than they should, so that a task writes some of them to a file.

	DsMemory new isShort

What a worker may use is the limit that its virtual machine was started with. A task may fill half of what the image left: the other half is for sorting, for encoding, and for what cannot leave the memory.
"
Class {
	#name : 'DsMemory',
	#superclass : 'Object',
	#instVars : [
		'threshold',
		'nextCheck',
		'base',
		'limit'
	],
	#category : 'Distributed-Jobs',
	#package : 'Distributed',
	#tag : 'Jobs'
}

{ #category : 'accessing' }
DsMemory >> defaultRoom [
	"The room of an image whose virtual machine has no limit."

	^ 1024 * 1024 * 1024
]

{ #category : 'initialization' }
DsMemory >> initialize [

	super initialize.
	nextCheck := 0.
	Smalltalk garbageCollect.
	base := self used.
	limit := Smalltalk vm parameterAt: 67.
	limit = 0 ifTrue: [ limit := base + self defaultRoom ].
	self kept: 0
]

{ #category : 'testing' }
DsMemory >> isShort [
	"A collection of garbage is done when the threshold seems passed. It must free a good part, or the next one would come at once.
	The one who asks writes something to a file when I answer true. I do not look again before an eighth of the threshold was added: a collection takes long, and until then I would count again what is being written."

	self used < (threshold max: nextCheck) ifTrue: [ ^ false ].
	Smalltalk garbageCollect.
	nextCheck := self used + (threshold // 8).
	^ self used > (threshold * 3 // 4)
]

{ #category : 'accessing' }
DsMemory >> kept: bytes [
	"The worker keeps that much for later tasks. The one that runs may fill half of the rest."

	threshold := base + bytes + limit // 2 max: base + bytes + (1024 * 1024)
]

{ #category : 'accessing' }
DsMemory >> roomForKept [
	"How much of what the image left the worker may keep for later tasks, when the user says nothing."

	^ limit - base // 3 max: 0
]

{ #category : 'accessing' }
DsMemory >> threshold [

	^ threshold
]

{ #category : 'accessing' }
DsMemory >> threshold: bytes [

	threshold := bytes
]

{ #category : 'accessing' }
DsMemory >> used [
	"The bytes of the old space that hold objects, dead ones included."

	^ (Smalltalk vm parameterAt: 1) - (Smalltalk vm parameterAt: 54)
]
