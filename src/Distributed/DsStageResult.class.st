"
I am what a task of a stage answers: the bytes of its value, written by columns when it is an array, and its counters.
"
Class {
	#name : 'DsStageResult',
	#superclass : 'Object',
	#instVars : [
		'bytes',
		'counters',
		'value'
	],
	#category : 'Distributed-Jobs',
	#package : 'Distributed',
	#tag : 'Jobs'
}

{ #category : 'instance creation' }
DsStageResult class >> value: anObject counters: aCounters [

	^ self new
		  setBytes: (DsSerializer bytesOf: anObject) counters: aCounters;
		  yourself
]

{ #category : 'accessing' }
DsStageResult >> counters [

	^ counters
]

{ #category : 'initialization' }
DsStageResult >> setBytes: aByteArray counters: aCounters [

	bytes := aByteArray.
	counters := aCounters
]

{ #category : 'accessing' }
DsStageResult >> value [
	"Read from the bytes at the first use, which are then forgotten."

	bytes ifNotNil: [
			value := DsSerializer objectFrom: bytes.
			bytes := nil ].
	^ value
]
