"
I am the output of the tasks that sort their elements, for an exchange by range.
"
Class {
	#name : 'DsSortOutput',
	#superclass : 'DsOutput',
	#instVars : [
		'order'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'instance creation' }
DsSortOutput class >> order: anOrder [

	^ self new
		  setOrder: anOrder;
		  yourself
]

{ #category : 'accessing' }
DsSortOutput >> label [

	^ 'sort, write as sorted runs'
]

{ #category : 'accessing' }
DsSortOutput >> order [

	^ order
]

{ #category : 'initialization' }
DsSortOutput >> setOrder: anOrder [

	order := anOrder
]

{ #category : 'accessing' }
DsSortOutput >> targetClass [

	^ DsSortTarget
]
