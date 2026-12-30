"
I stand for the DsMemory of a worker. Whoever tells me what is kept waits until a test allows it, so that the test can stop that process at this point.

	memory := DsSlowMemory new.
	store := DsKeptStore
		         directory: FileLocator temp / 'kept'
		         holder: { 'storage'. 'worker' }
		         memory: [ memory ].
	[ store reserve: 100 for: aStep ] fork.
	memory goOn
"
Class {
	#name : 'DsSlowMemory',
	#superclass : 'Object',
	#instVars : [
		'permits'
	],
	#category : 'Distributed-Tests-Processes',
	#package : 'Distributed-Tests',
	#tag : 'Processes'
}

{ #category : 'operations' }
DsSlowMemory >> goOn [
	"Nobody waits from now on."

	100 timesRepeat: [ permits signal ]
]

{ #category : 'initialization' }
DsSlowMemory >> initialize [

	super initialize.
	permits := Semaphore new
]

{ #category : 'accessing' }
DsSlowMemory >> kept: bytes [

	permits wait
]

{ #category : 'accessing' }
DsSlowMemory >> roomForKept [

	^ 1024 * 1024
]
