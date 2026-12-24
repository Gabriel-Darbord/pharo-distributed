"
I am the states of the keys seen so far, which a combiner makes.

	states := DsStates combiner: (DsReducer block: [ :a :b | a + b ]).
	states addAll: { 'a' -> 1. 'b' -> 2. 'a' -> 3 }.
	states do: [ :pair | Transcript show: pair printString; cr ]
"
Class {
	#name : 'DsStates',
	#superclass : 'Object',
	#instVars : [
		'combiner',
		'table'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'instance creation' }
DsStates class >> combiner: aCombiner [

	^ self new
		  setCombiner: aCombiner;
		  yourself
]

{ #category : 'adding' }
DsStates >> add: aPair [
	"The pair is the user's, who may give it again: the state gets a pair of its own."

	(table pairAt: aPair key)
		ifNil: [ table addMissing: aPair key -> (combiner stateFor: aPair value) ]
		ifNotNil: [ :known | known value: (combiner add: aPair value to: known value) ]
]

{ #category : 'adding' }
DsStates >> addAll: pairs [

	pairs do: [ :each | self add: each ]
]

{ #category : 'enumerating' }
DsStates >> do: aBlock [
	"Give key -> value for each key. The states are used up."

	table do: [ :each |
			each value: (combiner finish: each value).
			aBlock value: each ]
]

{ #category : 'adding' }
DsStates >> mergeAll: pairs [
	"The values are states that another one of us made."

	pairs do: [ :each |
			| known |
			known := table pairAt: each key.
			known ifNil: [ table addMissing: each ] ifNotNil: [ known value: (combiner merge: known value with: each value) ] ]
]

{ #category : 'initialization' }
DsStates >> setCombiner: aCombiner [

	combiner := aCombiner.
	table := DsKeyTable new
]

{ #category : 'accessing' }
DsStates >> size [
	"How many keys there are."

	^ table size
]

{ #category : 'operations' }
DsStates >> writeTo: aHashWriter [
	"Write the states, or the values that they hold, and forget them."

	table do: [ :each | combiner write: each to: aHashWriter ].
	table := DsKeyTable new
]
