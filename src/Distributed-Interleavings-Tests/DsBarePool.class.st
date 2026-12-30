"
I am a pool without files, network and clock, so that Interleavings can run all that I do. My one worker is a DsInstantWorker.

	pool := DsBarePool new.
	pool start.
	(pool submitTask: (DsTask new setBytes: #[  ] label: 'nothing')) waitAtMost: 1 second.
	pool stop
"
Class {
	#name : 'DsBarePool',
	#superclass : 'DsPool',
	#instVars : [
		'openCount'
	],
	#category : 'Distributed-Interleavings-Tests',
	#package : 'Distributed-Interleavings-Tests'
}

{ #category : 'private' }
DsBarePool >> close [
	"As my own launcher."

	
]

{ #category : 'initialization' }
DsBarePool >> initialize [

	super initialize.
	workerCount := 1.
	openCount := 0
]

{ #category : 'private' }
DsBarePool >> newDirectory [

	^ nil
]

{ #category : 'accessing' }
DsBarePool >> openCount [
	"How often I was opened and not closed."

	^ openCount
]

{ #category : 'private' }
DsBarePool >> openNetwork [

	openCount := openCount + 1.
	launcher := self
]

{ #category : 'private' }
DsBarePool >> removeDirectory [

	openCount := openCount - 1
]

{ #category : 'private - workers' }
DsBarePool >> startWorker [

	| worker |
	workerNumber := workerNumber + 1.
	worker := DsInstantWorker pool: self name: 'worker-' , workerNumber printString process: nil.
	workers add: worker.
	worker ready: Dictionary new.
	self assign
]

{ #category : 'tasks' }
DsBarePool >> submit [
	"Answer the future of a task that has nothing to do."

	^ self submitTask: (DsTask new
			   setBytes: #[  ] label: 'nothing';
			   yourself)
]

{ #category : 'private - dispatcher' }
DsBarePool >> tickForever [
	"There is no silence to look for."

	
]

{ #category : 'private - code' }
DsBarePool >> watchCode [
	"No code changes."

	
]
