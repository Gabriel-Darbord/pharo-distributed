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
		'states'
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

	| known |
	known := states associationAt: aPair key ifAbsent: [ nil ].
	known
		ifNil: [ states add: aPair key -> (combiner stateFor: aPair value) ]
		ifNotNil: [ known value: (combiner add: aPair value to: known value) ]
]

{ #category : 'adding' }
DsStates >> addAll: pairs [

	pairs do: [ :each | self add: each ]
]

{ #category : 'enumerating' }
DsStates >> do: aBlock [
	"Give key -> value for each key."

	states associationsDo: [ :each | aBlock value: each key -> (combiner finish: each value) ]
]

{ #category : 'adding' }
DsStates >> mergeAll: pairs [
	"The values are states that another one of us made."

	pairs do: [ :each |
			| known |
			known := states associationAt: each key ifAbsent: [ nil ].
			known ifNil: [ states add: each ] ifNotNil: [ known value: (combiner merge: known value with: each value) ] ]
]

{ #category : 'initialization' }
DsStates >> setCombiner: aCombiner [

	combiner := aCombiner.
	states := Dictionary new
]

{ #category : 'accessing' }
DsStates >> size [
	"How many keys there are."

	^ states size
]

{ #category : 'operations' }
DsStates >> writeTo: aHashWriter [
	"Write the states, or the values that they hold, and forget them."

	states associationsDo: [ :each | combiner write: each value of: each key to: aHashWriter ].
	states := Dictionary new
]
