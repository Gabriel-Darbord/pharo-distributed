"
I make one pair of the pairs that have the same key before they are written, for DsHashOutput. When the states grow too large for the memory I write those I have, and begin again: the partition that reads them merges them.

That is lost work when nearly each key comes once. So I look at the first records: when nine of ten had a new key, the next ones go to the file without a look at their key. After a while I try again, with twice as many records, since many keys that come again and again are also all new at first.
"
Class {
	#name : 'DsCombineTarget',
	#superclass : 'DsHashTarget',
	#instVars : [
		'states',
		'window',
		'left',
		'isPassing'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'accessing' }
DsCombineTarget class >> firstWindow [
	"How many records tell for the first time whether it pays to combine."

	^ 65536
]

{ #category : 'accessing' }
DsCombineTarget >> adder [

	^ [ :each |
		  isPassing
			  ifTrue: [ writer add: (output combiner statePairFor: each) ]
			  ifFalse: [ states add: each ].
		  left := left - 1.
		  left = 0 ifTrue: [ self decide ].
		  ((left bitAnd: 255) = 0 and: [ run isMemoryShort ]) ifTrue: [ states writeTo: writer ] ]
]

{ #category : 'private' }
DsCombineTarget >> decide [
	"The records of the window have passed. When their keys were not nearly all new, I combine up to the end."

	isPassing
		ifTrue: [
				isPassing := false.
				window := window * 2.
				left := window ]
		ifFalse: [
				states size * 10 > (window * 9) ifTrue: [
						states writeTo: writer.
						isPassing := true.
						left := window * 8 ] ]
]

{ #category : 'operations' }
DsCombineTarget >> finish [

	states writeTo: writer.
	^ super finish
]

{ #category : 'operations' }
DsCombineTarget >> open [

	super open.
	states := DsStates combiner: output combiner.
	isPassing := false.
	window := self class firstWindow.
	left := window
]
