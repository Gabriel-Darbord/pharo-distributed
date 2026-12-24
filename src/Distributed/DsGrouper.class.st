"
I am the combiner of #groupByKey. The state holds all the values, so that it is no smaller than they are: the values go through the exchange as they are.

	DsGrouper new finish: (DsGrouper new add: 2 to: (DsGrouper new stateFor: 1))
"
Class {
	#name : 'DsGrouper',
	#superclass : 'DsCombiner',
	#category : 'Distributed-Steps',
	#package : 'Distributed',
	#tag : 'Steps'
}

{ #category : 'combining' }
DsGrouper >> add: aValue to: aState [

	aState addLast: aValue.
	^ aState
]

{ #category : 'combining' }
DsGrouper >> finish: aState [

	^ aState asArray
]

{ #category : 'combining' }
DsGrouper >> merge: aState with: anotherState [

	aState addAll: anotherState.
	^ aState
]

{ #category : 'testing' }
DsGrouper >> sendsStates [

	^ false
]

{ #category : 'combining' }
DsGrouper >> stateFor: aValue [

	^ OrderedCollection with: aValue
]

{ #category : 'combining' }
DsGrouper >> write: aPair to: aWriter [

	aPair value do: [ :each | aWriter add: aPair key -> each ]
]
