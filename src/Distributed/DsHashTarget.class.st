"
I give the pairs to a DsHashWriter, for DsHashOutput.
"
Class {
	#name : 'DsHashTarget',
	#superclass : 'DsTarget',
	#instVars : [
		'writer'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'accessing' }
DsHashTarget >> adder [

	| target |
	target := writer.
	^ [ :each | target add: each ]
]

{ #category : 'operations' }
DsHashTarget >> finish [

	writer close.
	writer keepFile.
	run counters rowsWritten: writer rows.
	^ writer stored
]

{ #category : 'operations' }
DsHashTarget >> open [

	writer := DsHashWriter in: run partitions: output partitionCount
]
