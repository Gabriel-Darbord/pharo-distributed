"
I sort. Each task before me writes sorted runs. The first records of their chunks are a sample of all: from it I choose the bounds of my partitions. Each task after me merges what the runs hold between two bounds, so that the partitions, one after the other, are in order.
"
Class {
	#name : 'DsRangeExchange',
	#superclass : 'DsExchange',
	#category : 'Distributed-Plan',
	#package : 'Distributed',
	#tag : 'Plan'
}

{ #category : 'private' }
DsRangeExchange >> boundsFrom: stored [
	"A chunk stands for all its records: a bound comes each time that a partition's share of the records has passed. A bound that would leave a range empty is left out."

	| samples total share passed bounds |
	samples := stored flatCollect: [ :each | each runs flatCollect: [ :run | run collect: [ :chunk | chunk fourth -> chunk third ] ] ].
	samples isEmpty ifTrue: [ ^ #(  ) ].
	samples := samples asArray sort: [ :a :b | output order is: a key before: b key ].
	total := samples inject: 0 into: [ :sum :each | sum + each value ].
	share := total / partitionCount.
	passed := 0.
	bounds := OrderedCollection new.
	samples do: [ :each |
			(passed >= (share * (bounds size + 1)) and: [
				 output order is: (bounds ifEmpty: [ samples first key ] ifNotEmpty: [ bounds last ]) strictlyBefore: each key ]) ifTrue: [
				bounds add: each key ].
			passed := passed + each value ].
	^ bounds asArray
]

{ #category : 'accessing' }
DsRangeExchange >> piecesIn: aJob [
	"The bounds stay the same for a job: a task that runs again must find its range where it was."

	| stored bounds parts |
	stored := (aJob stagesFor: self) first values.
	bounds := aJob boundsOf: self ifAbsentPut: [ self boundsFrom: stored ].
	parts := stored collect: [ :each | each cutAt: bounds order: output order ].
	^ (1 to: bounds size + 1) collect: [ :index |
			  | range |
			  range := DsRange parts: (parts flatCollect: [ :each | each at: index ]).
			  index > 1 ifTrue: [ range low: (bounds at: index - 1) ].
			  index <= bounds size ifTrue: [ range high: (bounds at: index) ].
			  range ]
]
