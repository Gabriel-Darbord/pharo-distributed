"
I sort. Each task before me writes sorted runs. The first records of their chunks are a sample of all: from it I choose the bounds of my partitions. Each task after me merges what the runs hold between two bounds, so that the partitions, one after the other, are in order.
"
Class {
	#name : 'DsRangeExchange',
	#superclass : 'DsExchange',
	#instVars : [
		'bounds',
		'codeNumber'
	],
	#category : 'Distributed-Plan',
	#package : 'Distributed',
	#tag : 'Plan'
}

{ #category : 'plan' }
DsRangeExchange >> boundsFor: stored in: aPool [
	"I choose the bounds once. A task that runs again must find its range where it was, and so must a partition that is computed again next to others that were kept. When code has changed the order may be another one."

	| chosen |
	(bounds isNotNil and: [ codeNumber = aPool codeNumber ]) ifTrue: [ ^ bounds ].
	codeNumber := aPool codeNumber.
	chosen := self boundsFrom: stored.
	^ bounds := chosen
]

{ #category : 'private' }
DsRangeExchange >> boundsFrom: stored [
	"A chunk stands for all its records: a bound comes each time that a partition's share of the records has passed. A bound that would leave a range empty is left out."

	| samples total share passed chosen |
	samples := stored flatCollect: [ :each | each runs flatCollect: [ :run | run collect: [ :chunk | chunk fourth -> chunk third ] ] ].
	samples isEmpty ifTrue: [ ^ #(  ) ].
	samples := samples asArray sort: [ :a :b | output order is: a key before: b key ].
	total := samples inject: 0 into: [ :sum :each | sum + each value ].
	share := total / partitionCount.
	passed := 0.
	chosen := OrderedCollection new.
	samples do: [ :each |
			(passed >= (share * (chosen size + 1)) and: [
				 output order is: (chosen ifEmpty: [ samples first key ] ifNotEmpty: [ chosen last ]) strictlyBefore: each key ]) ifTrue: [
				chosen add: each key ].
			passed := passed + each value ].
	^ chosen asArray
]

{ #category : 'plan' }
DsRangeExchange >> piecesIn: aJob [

	| stored limits parts |
	stored := (aJob stagesFor: self) first values.
	limits := self boundsFor: stored in: aJob pool.
	parts := stored collect: [ :each | each cutAt: limits order: output order ].
	^ (1 to: limits size + 1) collect: [ :index |
			  | range |
			  range := DsRange parts: (parts flatCollect: [ :each | each at: index ]).
			  index > 1 ifTrue: [ range low: (limits at: index - 1) ].
			  index <= limits size ifTrue: [ range high: (limits at: index) ].
			  range ]
]
