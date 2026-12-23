"
I make one pair of the pairs that have the same key before they are written, for DsHashOutput. When the states grow too large for the memory I write those I have, and begin again: the partition that reads them merges them.
"
Class {
	#name : 'DsCombineTarget',
	#superclass : 'DsHashTarget',
	#instVars : [
		'states'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'accessing' }
DsCombineTarget >> adder [

	| count |
	count := 0.
	^ [ :each |
		  states add: each.
		  count := count + 1.
		  ((count bitAnd: 255) = 0 and: [ run isMemoryShort ]) ifTrue: [ states writeTo: writer ] ]
]

{ #category : 'operations' }
DsCombineTarget >> finish [

	states writeTo: writer.
	^ super finish
]

{ #category : 'operations' }
DsCombineTarget >> open [

	super open.
	states := DsStates combiner: output combiner
]
