"
I say how the values of one key become one value. For each key there is a state: it starts from a first value, takes other values, is merged with the states that other partitions made, and gives the result.

My subclasses say how. A state goes through the exchange in place of the values it holds, when that is smaller (#sendsStates).

	combiner := DsReducer block: [ :a :b | a + b ].
	combiner merge: (combiner add: 2 to: (combiner stateFor: 1)) with: 10
"
Class {
	#name : 'DsCombiner',
	#superclass : 'Object',
	#category : 'Distributed-Steps',
	#package : 'Distributed',
	#tag : 'Steps'
}

{ #category : 'combining' }
DsCombiner >> add: aValue to: aState [
	"Answer the state after it took the value."

	^ self subclassResponsibility
]

{ #category : 'combining' }
DsCombiner >> finish: aState [
	"Answer the value of the key."

	^ aState
]

{ #category : 'combining' }
DsCombiner >> merge: aState with: anotherState [

	^ self subclassResponsibility
]

{ #category : 'testing' }
DsCombiner >> sendsStates [
	"Whether a state goes to a file instead of the values that made it."

	^ true
]

{ #category : 'combining' }
DsCombiner >> stateFor: aValue [

	^ self subclassResponsibility
]

{ #category : 'combining' }
DsCombiner >> statePairFor: aPair [
	"Answer key -> the state of one value."

	^ aPair key -> (self stateFor: aPair value)
]

{ #category : 'combining' }
DsCombiner >> write: aPair to: aWriter [
	"The pair is key -> state."

	aWriter add: aPair
]
