"
I stand for a worker that answers each task in a process of its own, without a network. The answer has no bytes: ask whether the future has ended, not for its value.
"
Class {
	#name : 'DsInstantWorker',
	#superclass : 'DsWorkerProxy',
	#category : 'Distributed-Interleavings-Tests',
	#package : 'Distributed-Interleavings-Tests'
}

{ #category : 'testing' }
DsInstantWorker >> isLocal [
	"So that the pool does not start another one."

	^ true
]

{ #category : 'sending' }
DsInstantWorker >> send: aKind id: anInteger bytes: aByteArray [

	aKind = #task ifFalse: [ ^ self ].
	[ pool dispatch: [ pool worker: self sent: (DsFrame kind: #result id: anInteger bytes: #[  ]) ] ] forkAt:
		Processor userSchedulingPriority
]
